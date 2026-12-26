local version = ZOI.VERSION or "2.1.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Fedora's sources file
-- (sha512). Upstream signs nothing (Arch Linux builds the git tag).
local sha512 =
	"f1327a64e0a1dc0f08d2e2355271feb34194753de1d622a0259e23fc751d2720af9b4a06555e0d5f7e86d00765e7400cdc246727cceb0715bf991a278c0dedb9"

-- Client library of usbmuxd, multiplexing TCP connections to iOS devices
-- over USB, as Arch Linux builds it, with the iproxy and inetcat tools. Split
-- into:
--   main: libusbmuxd-2.0.so.7, iproxy and inetcat
--   dev:  its headers, .so link and pkg-config file

metadata({
	name = "libusbmuxd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Client library to multiplex connections from and to iOS devices",
	website = "https://libimobiledevice.org/",
	git = "https://github.com/libimobiledevice/libusbmuxd",
	-- The library LGPL-2.1-or-later, the tools GPL-2.0-or-later.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libimobiledevice project",
		website = "https://libimobiledevice.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "iproxy", "inetcat" },
		dev = {},
	},
	sub_provides = {
		main = { "libusbmuxd-2.0.so" },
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
			libs = { "libusbmuxd-2.0.so.7" },
			commands = { "iproxy" },
			hints = { dnf = "libusbmuxd", pacman = "libusbmuxd", apt = "libusbmuxd-2.0-7" },
		},
	},
	tags = { "c", "library", "apple", "ios", "usb" },
	sources = {
		{
			url = "https://github.com/libimobiledevice/libusbmuxd/releases/download/" .. version .. "/libusbmuxd-" .. version .. ".tar.bz2",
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
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/libimobiledevice-glue:dev",
					"zoi:@main/libplist:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@main/libimobiledevice-glue",
					"zoi:@main/libplist",
				},
			},
			dev = {
				required = {
					-- libusbmuxd-2.0.pc requires its pkg-config file
					"zoi:@main/libimobiledevice-glue:dev",
					"zoi:@main/libplist:dev",
					"zoi:@main/libusbmuxd",
				},
			},
		},
	},
})

local src = "libusbmuxd-" .. version
local dev_files = { "usr/include", "usr/lib/libusbmuxd-2.0.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--sysconfdir=/etc", "--localstatedir=/var" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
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
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/iproxy" --version | grep -F "$VER"
			test -e "$ROOT/usr/lib/libusbmuxd-2.0.so.7"
			ls "$ROOT"/usr/share/man/man1/iproxy.1* >/dev/null
		]],
		dev = [[pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libusbmuxd-2.0]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
