local version = ZOI.VERSION or "2.19.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's release
-- tarball, which is not signed. Arch Linux has 2.20 from git, with no
-- published tarball hash.
local sha512 =
	"0c476a0c2ed7a4eabd149767c6e6fb372090dfd582b93ae738c9bd3dda94a2fc1c0b7da4b400422a3bc3650c9b98c9956ba9181b29f9b7c57f08763e20b7c8ac"

-- As Arch Linux builds it (autotools, JPEG and TIFF support for the
-- utilities), with upstream's tests; split as Alpine Linux splits it so the
-- library does not pull in libjpeg and libtiff:
--   main:  liblcms2.so.2
--   dev:   the header, liblcms2.so and the pkg-config file
--   utils: jpgicc, linkicc, psicc, tificc, transicc and their manual pages
-- core/ffmpeg (--enable-lcms2), core/openjpeg2 and core/libplacebo link it.

metadata({
	name = "lcms2",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Small-footprint colour management engine (Little CMS 2)",
	website = "https://www.littlecms.com/",
	git = "https://github.com/mm2/Little-CMS",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marti Maria",
		website = "https://www.littlecms.com/",
	},
	sub_packages = { "main", "dev", "utils" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		utils = { "jpgicc", "linkicc", "psicc", "tificc", "transicc" },
	},
	sub_provides = {
		main = { "liblcms2.so" },
		dev = {},
		utils = {},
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
			libs = { "liblcms2.so.2" },
			hints = { dnf = "lcms2", pacman = "lcms2", apt = "liblcms2-2" },
		},
		utils = {
			commands = { "transicc" },
			hints = { dnf = "lcms2-utils", pacman = "lcms2", apt = "liblcms2-utils" },
		},
	},
	tags = { "c", "library", "cli", "graphics", "color" },
	sources = {
		{
			url = "https://github.com/mm2/Little-CMS/releases/download/lcms"
				.. version
				.. "/lcms2-"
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
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtiff:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/lcms2",
				},
			},
			utils = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtiff",
				},
			},
		},
	},
})

local src = "lcms2-" .. version
local utils_files = { "usr/bin", "usr/share/man/man1" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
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
		files.keep({ "usr/lib/liblcms2.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/liblcms2.so", "usr/lib/pkgconfig" })
	elseif sub == "utils" then
		files.keep(utils_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test suite (colour transforms and profiles).
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/liblcms2.so.2"
		]],
		dev = [[
			test -f "$ROOT/usr/include/lcms2.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" lcms2
		]],
		-- transicc converts a Lab colour with the built-in profiles.
		utils = [[
			echo '50 0 0' | LD_LIBRARY_PATH="$PWD/$SRC/src/.libs" "$ROOT/usr/bin/transicc" -i '*Lab' -o '*sRGB' | grep -q '[0-9]'
			readelf -d "$ROOT/usr/bin/tificc" | grep -q 'libtiff'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
