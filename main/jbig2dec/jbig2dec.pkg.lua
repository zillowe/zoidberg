local version = ZOI.VERSION or "0.20"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). Upstream publishes no signature (Arch
-- Linux builds the 0.20 commit from git).
local sha512 =
	"74d40b4d5b21dcb2b6ed15de84e9ef292774783547d0a36c7185740f3fe34341665b4aa756369d27d158404f15f36f3edd2fd1a8187a196d08c9b06ab3d04101"

-- JBIG2 decoder, as Arch Linux builds it (with PNG output), from the
-- release tarball, whose configure is already generated. Ghostscript and
-- poppler-free PDF tools use it.
-- Split into main (libjbig2dec, jbig2dec and its manual page) and dev
-- (headers, .so link and pkg-config file).

metadata({
	name = "jbig2dec",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Decoder implementation of the JBIG2 image compression format",
	website = "https://jbig2dec.com/",
	git = "https://github.com/ArtifexSoftware/jbig2dec",
	license = "AGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Artifex Software",
		website = "https://jbig2dec.com/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "jbig2dec" },
		dev = {},
	},
	sub_provides = {
		main = { "libjbig2dec.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libjbig2dec.so.0" },
			hints = { dnf = "jbig2dec-libs", pacman = "jbig2dec", apt = "libjbig2dec0" },
		},
	},
	tags = { "c", "library", "image", "jbig2", "pdf" },
	sources = {
		{
			url = "https://github.com/ArtifexSoftware/jbig2dec/releases/download/"
				.. version
				.. "/jbig2dec-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libpng",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libpng",
				},
			},
			dev = {
				required = {
					"zoi:@main/jbig2dec",
				},
			},
		},
	},
})

local src = "jbig2dec-" .. version
local dev_files = { "usr/include", "usr/lib/libjbig2dec.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--with-libpng" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests (arithmetic decoder, Huffman tables, SHA-1),
		-- then the staged program decodes the standard's Annex H example to
		-- PBM and PNG.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libjbig2dec.so.0"
			"$ROOT/usr/bin/jbig2dec" --version | grep -q "$VER"
			"$ROOT/usr/bin/jbig2dec" -t pbm -o jbig2-test.pbm "$SRC/annex-h.jbig2"
			head -c 2 jbig2-test.pbm | grep -q 'P4'
			"$ROOT/usr/bin/jbig2dec" -t png -o jbig2-test.png "$SRC/annex-h.jbig2"
			head -c 8 jbig2-test.png | grep -q 'PNG'
			ls "$ROOT"/usr/share/man/man1/jbig2dec.1* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/jbig2.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion jbig2dec)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
