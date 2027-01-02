local version = ZOI.VERSION or "7.0.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- VideoLAN's release tarball; the hash matches Gentoo's Manifest. VideoLAN
-- signs it (key 65F7C6B4206BD057A7EB73787180713BE58D1ADC, which Arch Linux
-- lists too) with SHA-1, which Zoi's verifier rejects. gpg verifies the
-- signature; the pinned hash is the trust anchor.
local sha512 =
	"4df6336050f3b79ca2edafac28dd0383b950272ba6d8ebe6e43a85eddc737ce740d72a3fc1fa03c26fc5f285125e3672a022555a5399259386b2036c467a47f3"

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
					"zoi:@core/gcc",
					"zoi:@core/libdvdread:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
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
		meson.setup(src, "build", { "-Ddefault_library=shared" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	meson.install("build")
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
