local version = ZOI.VERSION or "1.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (GitHub); the hash is the one in Gentoo's Manifest.
-- Upstream signs nothing.
local sha512 =
	"b2df64305ae0211872d85e1b1d6485018ef7cfe76e69bedad16e612608b2c5c8b12b948b502a3f40291c2c0b20e130c76fee582e7af8af4393c8bc1b7651d0d9"

-- libspnav, the client library for 3D mice (3Dconnexion and others), as
-- Arch Linux builds it, without the static library. It talks to the
-- spacenavd daemon, which is not packaged; without a daemon, programs that
-- use the library simply see no 3D mouse.
--   main: the library
--   dev:  the headers, the .so link and the pkg-config file

metadata({
	name = "libspnav",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Client library for 3D input devices (space navigators)",
	website = "https://spacenav.sourceforge.net/",
	git = "https://github.com/FreeSpacenav/libspnav",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "John Tsiombikas",
		website = "https://spacenav.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libspnav.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				libs = { "libspnav.so.0" },
				hints = { dnf = "libspnav", pacman = "libspnav", apt = "libspnav0" },
		},
	},
	tags = { "c", "library", "input" },
	sources = {
		{
			url = "https://github.com/FreeSpacenav/libspnav/releases/download/v"
				.. version
				.. "/libspnav-"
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
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/tar",
					"zoi:@core/xorg/libx11:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
			"zoi:@core/python",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
				},
			},
			dev = {
				required = {
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/libspnav",
				},
			},
		},
	},
})

local src = "libspnav-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libspnav.so",
	"usr/share/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-debug" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/libspnav.a" })
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library, without a daemon: opening fails cleanly.
		main = [[
			python3 -I -c 'import ctypes, sys; sys.exit(ctypes.CDLL(sys.argv[1]).spnav_open() != -1)' "$ROOT/usr/lib/libspnav.so.0"
			readelf -d "$ROOT/usr/lib/libspnav.so.0" | grep -q 'SONAME.*libspnav\.so\.0'
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/spnav.h"
			pkg-config --with-path="$ROOT/usr/share/pkgconfig" --exists spnav
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
