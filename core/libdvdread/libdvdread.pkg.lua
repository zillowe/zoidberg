local version = ZOI.VERSION or "7.1.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- VideoLAN's release tarball; the hash matches Gentoo's Manifest. VideoLAN
-- signs it (key 65F7C6B4206BD057A7EB73787180713BE58D1ADC, which Arch Linux
-- lists too) with SHA-1, which Zoi's verifier rejects. gpg verifies the
-- signature; the pinned hash is the trust anchor.
local sha512 =
	"4516788708698dbce07181627a228a67daccaaee27d706aa5478dafb02a4e520fbb89c8f8a028f8a135d162eb96ffb36169134c3da75c709be7a2bcb7477d34b"

-- As Arch Linux and Alpine Linux build it: shared only, libdvdcss not
-- linked (it is loaded at run time if present; it is not packaged).
-- core/libdvdnav and core/ffmpeg (--enable-libdvdread, the dvdvideo
-- demuxer) link it.

metadata({
	name = "libdvdread",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for reading DVD-Video discs",
	website = "https://www.videolan.org/developers/libdvdnav.html",
	git = "https://code.videolan.org/videolan/libdvdread.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "VideoLAN and the libdvdread authors",
		website = "https://www.videolan.org/developers/libdvdnav.html",
	},
	-- main: libdvdread.so.8
	-- dev: the headers, libdvdread.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libdvdread.so" },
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
			libs = { "libdvdread.so.8" },
			hints = { dnf = "libdvdread", pacman = "libdvdread", apt = "libdvdread8t64" },
		},
	},
	tags = { "c", "library", "video", "dvd" },
	sources = {
		{
			url = "https://download.videolan.org/pub/videolan/libdvdread/"
				.. version
				.. "/libdvdread-"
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
				},
			},
			dev = {
				required = {
					"zoi:@core/libdvdread",
				},
			},
		},
	},
})

local src = "libdvdread-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddefault_library=shared", "-Dlibdvdcss=disabled" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libdvdread.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libdvdread.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT/usr/lib/libdvdread.so.8" | grep -q 'SONAME.*libdvdread.so.8'
			readelf -Ws --dyn-syms "$ROOT/usr/lib/libdvdread.so.8" | grep -q ' DVDOpen$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/dvdread/dvd_reader.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion dvdread)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
