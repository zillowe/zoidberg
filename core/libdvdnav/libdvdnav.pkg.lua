local version = ZOI.VERSION or "6.1.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for VideoLAN's release
-- tarball. Arch Linux has 7.0.0 (now built with Meson) from git, with no
-- published tarball hash.
local sha512 =
	"889bc987113189bfdfc1ebf603b256e5b228be37196455dcfdc7f66debe18e7298b82b807e86ff18a8925e491395ed4007c87cf18ba1ff1ccc213d86f5342a10"

-- As Arch Linux and Alpine Linux build it: shared only, on core/libdvdread.
-- core/ffmpeg links it (--enable-libdvdnav, the dvdvideo demuxer).

metadata({
	name = "libdvdnav",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for DVD-Video menu navigation",
	website = "https://www.videolan.org/developers/libdvdnav.html",
	git = "https://code.videolan.org/videolan/libdvdnav.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "VideoLAN and the libdvdnav authors",
		website = "https://www.videolan.org/developers/libdvdnav.html",
	},
	-- main: libdvdnav.so.4
	-- dev: the headers, libdvdnav.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libdvdnav.so" },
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
			libs = { "libdvdnav.so.4" },
			hints = { dnf = "libdvdnav", pacman = "libdvdnav", apt = "libdvdnav4" },
		},
	},
	tags = { "c", "library", "video", "dvd" },
	sources = {
		{
			url = "https://download.videolan.org/pub/videolan/libdvdnav/"
				.. version
				.. "/libdvdnav-"
				.. version
				.. ".tar.bz2",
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
					"zoi:@core/libdvdread:dev",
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
					"zoi:@core/libdvdread",
				},
			},
			dev = {
				required = {
					"zoi:@core/libdvdnav",
					"zoi:@core/libdvdread:dev",
				},
			},
		},
	},
})

local src = "libdvdnav-" .. version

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
	-- archives or duplicated documentation.
	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/share/doc" })
	if sub == "main" then
		files.keep({ "usr/lib/libdvdnav.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libdvdnav.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libdvdnav.so.4" | grep -q 'libdvdread.so.8'
			readelf -Ws --dyn-syms "$ROOT/usr/lib/libdvdnav.so.4" | grep -q ' dvdnav_open$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/dvdnav/dvdnav.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion dvdnav)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
