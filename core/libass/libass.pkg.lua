local version = ZOI.VERSION or "0.17.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's release
-- tarball. Arch Linux builds the signed git tag instead.
local sha512 =
	"b9e06023e9f5760ba1946f8dbcd8c411908bc6c77030099098f8252edabd31c98a6523cffb7cccf7b62e12bb374d136600a98e29a7916ccc218100ff694bfb7c"

-- As Arch Linux builds it: FreeType, FriBidi, HarfBuzz, Fontconfig and
-- libunibreak, NASM for the x86 assembly, shared only. Upstream's
-- regression tests compare rendered images (--enable-test, libpng); they
-- are built and run here too. core/ffmpeg links it (--enable-libass).

metadata({
	name = "libass",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable subtitle renderer for the ASS/SSA subtitle format",
	website = "https://github.com/libass/libass",
	git = "https://github.com/libass/libass",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libass contributors",
		website = "https://github.com/libass/libass",
	},
	-- main: libass.so.9
	-- dev: the headers, libass.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libass.so" },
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
			libs = { "libass.so.9" },
			hints = { dnf = "libass", pacman = "libass", apt = "libass9" },
		},
	},
	tags = { "c", "library", "subtitles", "text", "video" },
	sources = {
		{
			url = "https://github.com/libass/libass/releases/download/"
				.. version
				.. "/libass-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/harfbuzz",
					"zoi:@core/libpng",
					"zoi:@core/libunibreak:dev",
					"zoi:@core/make",
					"zoi:@core/nasm",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/fribidi",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/libunibreak",
				},
			},
			dev = {
				required = {
					"zoi:@core/fribidi:dev",
					"zoi:@core/libass",
					"zoi:@core/libunibreak:dev",
				},
			},
		},
	},
})

local src = "libass-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--disable-static",
			"--enable-fontconfig",
			"--enable-libunibreak",
			"--enable-test",
		})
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
		files.keep({ "usr/lib/libass.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libass.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's regression tests, then the staged library's links.
		main = [[
			make -C "$SRC" check
			for lib in libfribidi libharfbuzz libfontconfig libunibreak; do
				readelf -d "$ROOT/usr/lib/libass.so.9" | grep -q "$lib"
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/ass/ass.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libass
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
