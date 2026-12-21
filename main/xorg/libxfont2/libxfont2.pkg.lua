local version = ZOI.VERSION or "2.0.10"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums (Arch Linux builds the signed git tag).
local sha512 =
	"46ee0d4859cafd691b69936ad416d83e3867ea93aee05419fec15cbdabab42f3c9eccef12eb150cfcd8ced78a65f3dcd81532fae755d16e8b43ea82266f8a058"
-- Upstream signs the release with 3C2C43D9447D5938EF4551EBE23B7E70B467F0BF
-- (Peter Hutterer, listed by Arch Linux), but that key is bound with SHA-1
-- self-signatures, which Zoi's verifier (Sequoia's standard policy)
-- rejects; the pinned hash is the trust anchor.

-- As Arch Linux builds it (configure's defaults: FreeType for scalable
-- fonts, the bitmap font readers, zlib for compressed fonts); the tarball is
-- built instead of Arch's git checkout, so no autoreconf is needed. In main/xorg rather than
-- core/xorg: only Xwayland uses it.
-- Split as Rocky Linux splits X.Org libraries: main has the shared
-- library, dev the headers, .so link and pkg-config file.

metadata({
	name = "libxfont2",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X11 font rasterisation library",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxfont",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxfont",
	license = "BSD-2-Clause AND BSD-4-Clause-UC AND HPND-sell-variant AND MIT-open-group AND SMLNJ AND X11",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libXfont2.so" },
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
			libs = { "libXfont2.so.2" },
			hints = { dnf = "libXfont2", pacman = "libxfont2" },
		},
	},
	tags = { "c", "library", "x11", "xorg", "font" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libXfont2-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libfontenc:dev",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/xorg/xtrans",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/glibc",
					"zoi:@core/xorg/libfontenc",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/xorg/libfontenc:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@main/xorg/libxfont2",
				},
			},
		},
	},
})

local src = "libXfont2-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--sysconfdir=/etc", "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libXfont2.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libXfont2.so.*" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests (font file name handling, the UTF-8 and
		-- bitmap helpers), then the staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libXfont2.so.2"
			readelf -d "$ROOT/usr/lib/libXfont2.so.2" | grep -q 'libfreetype'
		]],
		dev = [[
			test -f "$ROOT/usr/include/X11/fonts/libxfont2.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion xfont2)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
