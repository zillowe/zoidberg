local version = ZOI.VERSION or "2.3.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball, checked against its signature with the key of the
-- author, Thomas Bernard (listed by Arch Linux). The hash matches Gentoo's
-- Manifest.
local sha512 =
	"b0e900791e93705fa9f25499f7373001cc95a257cbf8f0358d00533e851d746c2157012f2fef7e1884eaf730615e2b06a218ab2a83097736148cc3cc6cbf8bd7"
local signing_keys = { "751E9FF6944A3B36A5432216DB511043A31ACAAF" }

-- MiniUPnPc, the UPnP client library that opens ports on home routers, as
-- Arch Linux builds it, without the static library and the Python module.
-- Godot (@main/godot) uses it. The library tells routers the system it was
-- built on; a fixed name is put in place of the build machine's kernel.
--   main: the library, upnpc, upnp-listdevices and external-ip
--   dev:  the headers, the .so link and the pkg-config file

metadata({
	name = "miniupnpc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "UPnP IGD client library and tools, for opening ports on routers",
	website = "https://miniupnp.tuxfamily.org/",
	git = "https://github.com/miniupnp/miniupnp",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Bernard",
		website = "https://miniupnp.tuxfamily.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "upnpc", "upnp-listdevices", "external-ip" },
		dev = {},
	},
	sub_provides = {
		main = { "libminiupnpc.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
				commands = { "upnpc" },
				libs = { "libminiupnpc.so.21" },
				hints = { dnf = "miniupnpc", pacman = "miniupnpc", apt = "miniupnpc" },
		},
	},
	tags = { "c", "library", "cli", "network", "upnp" },
	sources = {
		{
			url = {
				"https://miniupnp.tuxfamily.org/files/miniupnpc-" .. version .. ".tar.gz",
				"https://github.com/miniupnp/miniupnp/releases/download/miniupnpc_"
					.. version:gsub("%.", "_")
					.. "/miniupnpc-"
					.. version
					.. ".tar.gz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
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
					"zoi:@core/sed",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/pkgconf",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/miniupnpc",
				},
			},
		},
	},
})

local src = "miniupnpc-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libminiupnpc.so",
	"usr/lib/pkgconfig",
	"usr/share/man",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			sed -i 's/^OS_VERSION=`uname -r`$/OS_VERSION=rolling/' updateminiupnpcstrings.sh
			grep -qx 'OS_VERSION=rolling' updateminiupnpcstrings.sh
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/libminiupnpc.a" })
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
		-- Upstream's tests (as Arch Linux's check()), then the staged library.
		main = [[
			make -C "$SRC" check
			readelf -d "$ROOT/usr/lib/libminiupnpc.so.21" | grep -q 'SONAME.*libminiupnpc\.so\.21'
			test -x "$ROOT/usr/bin/upnpc"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/miniupnpc/miniupnpc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion miniupnpc)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version, SRC = src })
	return true
end
