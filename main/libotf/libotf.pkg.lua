local version = ZOI.VERSION or "0.9.16"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (the m17n project's Savannah downloads); the
-- hash matches Fedora's sources file (sha512). Upstream's signature is a
-- SHA-1 one, which Zoi rejects, so the hash alone pins the tarball.
local sha512 =
	"0f68c45c1224f02dc0f1a8e9915dd9c1c70d71259b4e2f7bbd4fbec6426e58d4a26e4cbf28dbb8ed051ba6f532f99fc4e74b4ddf97a93ec947fa6260c875d0b4"
-- Arch Linux's patch: FreeType through pkg-config, as freetype-config is
-- gone.
local patches = {
	"0001-replace-freetype-config.patch",
}

-- libotf, the OpenType font library of the m17n project (reading
-- OpenType layout tables and driving them on FreeType faces), as Arch
-- Linux builds it, with its otfdump, otflist, otftobdf and otfview
-- (Xaw) tools. m17n-lib's shaping (@main/m17n-lib) uses it. Upstream has
-- no tests; test() runs the staged otfdump.
-- Split into main (the library and tools) and dev (headers, .so link,
-- pkg-config file and libotf-config; Arch keeps them in the one package).

local sources = {
	{
		url = "https://download.savannah.gnu.org/releases/m17n/libotf-" .. version .. ".tar.gz",
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "libotf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "OpenType Font library",
	website = "https://www.nongnu.org/m17n/",
	git = "https://git.savannah.nongnu.org/git/m17n/libotf.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kenichi Handa and the m17n project",
		website = "https://www.nongnu.org/m17n/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "otfdump", "otflist", "otftobdf", "otfview" },
		dev = { "libotf-config" },
	},
	sub_provides = {
		main = { "libotf.so" },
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
			libs = { "libotf.so.1" },
			hints = { dnf = "libotf", pacman = "libotf", apt = "libotf1" },
		},
	},
	tags = { "c", "library", "fonts", "opentype", "i18n" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libice:dev",
					"zoi:@core/xorg/libsm:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxaw:dev",
					"zoi:@core/xorg/libxmu:dev",
					"zoi:@core/xorg/libxt:dev",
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
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxaw",
					"zoi:@core/xorg/libxt",
				},
			},
			dev = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@main/libotf",
				},
			},
		},
	},
})

local src = "libotf-" .. version
local dev_files = {
	"usr/bin/libotf-config",
	"usr/include",
	"usr/lib/libotf.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
		-- The patched configure.ac, as Arch Linux regenerates it.
		sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/libotf.la]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library and tools; otfdump reads a font when the build
		-- host has one.
		main = [[
			test -e "$ROOT/usr/lib/libotf.so.1"
			readelf -d "$ROOT/usr/bin/otfview" | grep -q 'libXaw'
			font="$(find /usr/share/fonts -name '*.otf' -o -name '*.ttf' 2>/dev/null | head -n 1)"
			if [ -n "$font" ]; then
				LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/otfdump" "$font" > otfdump.txt
				test -s otfdump.txt
			fi
		]],
		dev = [[
			test -f "$ROOT/usr/include/otf.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libotf
			test -x "$ROOT/usr/bin/libotf-config"
		]],
	}
	sh.run(checks[sub])
	return true
end
