local version = ZOI.VERSION or "1.1.3"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's APKBUILD (sha512) for upstream's release tarball.
-- Upstream publishes no signature (Arch Linux builds the unsigned git tag).
local sha512 =
	"2068396658d43f0b1a52f96d6ffc6836271cc39e0fad89ce21980445be04da2792e2191bfc49130b2c6f640c7592010594dce1d5928c9eaa7e3290cc3e4f81d8"

-- H.265 decoder, for @main/libheif and @main/gstreamer/gst-plugins-bad. The encoder
-- and its program enc265 (Arch Linux builds them from the git tag) are not
-- built: upstream leaves them out of its release tarballs, and nothing uses
-- them. dec265 has its SDL display (core/sdl2-compat, optional
-- in Arch Linux, required by the tools sub-package here).
-- Split into main (libde265), dev (headers, .so link, pkg-config and CMake
-- files) and tools (dec265).

metadata({
	name = "libde265",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Open H.265 video codec implementation",
	website = "https://github.com/strukturag/libde265",
	git = "https://github.com/strukturag/libde265",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "struktur AG and the libde265 contributors",
		website = "https://www.libde265.org/",
	},
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "dec265" },
	},
	sub_provides = {
		main = { "libde265.so" },
		dev = {},
		tools = {},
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
			libs = { "libde265.so.0" },
			hints = { dnf = "libde265", pacman = "libde265", apt = "libde265-0" },
		},
	},
	tags = { "c++", "library", "video", "codec", "hevc" },
	sources = {
		{
			url = "https://github.com/strukturag/libde265/releases/download/v"
				.. version
				.. "/libde265-"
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/sdl2-compat:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libde265",
				},
			},
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/sdl2-compat",
					"zoi:@main/libde265",
				},
			},
		},
	},
})

local src = "libde265-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libde265.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DENABLE_ENCODER=OFF",
			"-DENABLE_SDL=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/bin" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "tools" then
		files.keep({ "usr/bin" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream ships no test data in the tarball (Arch Linux runs no
	-- tests): the staged files are checked, and the programs start with the
	-- just-built library and print their usage.
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libde265.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libde265/de265.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libde265)" = "$VER"
		]],
		tools = [[
			export LD_LIBRARY_PATH="$PWD/build/libde265"
			"$ROOT/usr/bin/dec265" -h 2>&1 | grep -qi 'usage'
			readelf -d "$ROOT/usr/bin/dec265" | grep -q 'libSDL2'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
