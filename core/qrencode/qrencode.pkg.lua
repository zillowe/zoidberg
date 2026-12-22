local version = ZOI.VERSION or "4.1.1"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's own tarballs (fukuchi.org) are gone; the project page now
-- points to GitHub, which has no release files, so this is GitHub's archive
-- of the v4.1.1 tag (Arch Linux builds the same tag from git). The hash
-- matches Alpine Linux's APKBUILD (libqrencode). Upstream signs nothing.
local sha512 =
	"584106e7bcaaa1ef2efe63d653daad38d4ff436eb4b185a1db3c747169c1ffa74149c3b1329bb0b8ae007903db0a7034aabf135cc196d91a37b5c61348154a65"

-- Built as Arch Linux builds it: the library and the qrencode tool (PNG
-- output through libpng). The tag archive has no configure script, so it
-- is generated as Arch does. Unlike Arch, upstream's test programs are
-- built too (--with-tests, as Alpine Linux) so test() can run them; they
-- are not installed. Arch's make dependency SDL2 is only for the
-- view_qrcode test viewer (interactive, never run or installed), so
-- @core/sdl2-compat is left out.

metadata({
	name = "qrencode",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library and tool for encoding data in a QR Code symbol",
	website = "https://fukuchi.org/works/qrencode/",
	git = "https://github.com/fukuchi/libqrencode",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kentaro Fukuchi",
		website = "https://fukuchi.org/",
	},
	bins = { "qrencode" },
	provides = { "libqrencode.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libqrencode.so.4" },
		hints = { dnf = "qrencode-libs", pacman = "qrencode", apt = "libqrencode4" },
	},
	tags = { "c", "library", "cli", "qrcode" },
	sources = {
		{
			url = "https://github.com/fukuchi/libqrencode/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "libqrencode-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libpng",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libpng",
		},
	},
})

local src = "libqrencode-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
	end)
end

function build()
	autotools.configure(src, { "--disable-static", "--with-tests" })
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (encoder, masks, Reed-Solomon, split input, ...),
	-- then the staged tool writing a PNG and a terminal QR code.
	autotools.check(src)
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/qrencode" --version 2>&1 | grep -F "$VER"
		w="$(mktemp -d "$PWD/qrencode-test.XXXXXX")"
		"$ROOT/usr/bin/qrencode" -o "$w/zoi.png" "https://zillowe.qzz.io"
		head -c 8 "$w/zoi.png" | od -An -tx1 | grep -q '89 50 4e 47'
		"$ROOT/usr/bin/qrencode" -t UTF8 zoi | grep -q '█'
		rm -rf "$w"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libqrencode
	]], { VER = version })
	return true
end
