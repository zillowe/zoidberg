local version = ZOI.VERSION or "1.91.6"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the v1.91.6 tag (upstream publishes no other tarball
-- and signs nothing; Arch Linux builds the git tag). The hash matches
-- Fedora's sources file (sha512).
local sha512 =
	"1bda4a425ed75b7c38b2555b0e892463a8206dca4845cb49227550f5fae08d0346f9bb7a6c427d88a21a2ce9c80a229bd26e480d0fb31a6c6bc0bc87ce3ba3bd"

-- The power device daemon (batteries, UPSes, peripherals), as Arch Linux
-- builds it: iOS device batteries through libimobiledevice, GObject
-- introspection data, the gtk-doc reference and the manual pages, without
-- the installed tests. Split into:
--   main: upowerd, upower, libupower-glib.so.3 and its typelib, the unit,
--         udev rules and D-Bus files
--   dev:  its headers, libupower-glib.so, pkg-config file and GIR
--   docs: the API reference
-- Upstream's tests run as in Arch Linux (the integration tests mock the
-- devices with umockdev and the buses with python-dbusmock). Reading the
-- charge of iOS devices also needs usbmuxd running.

metadata({
	name = "upower",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Abstraction for enumerating power devices and querying their history and statistics",
	website = "https://upower.freedesktop.org",
	git = "https://gitlab.freedesktop.org/upower/upower",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes, Bastien Nocera and the UPower contributors",
		website = "https://upower.freedesktop.org",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "upower" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libupower-glib.so" },
		dev = {},
		docs = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/UPower/UPower.conf" },
		dev = {},
		docs = {},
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
			libs = { "libupower-glib.so.3" },
			commands = { "upower" },
			hints = { dnf = "upower", pacman = "upower", apt = "upower" },
		},
	},
	tags = { "c", "daemon", "dbus", "power", "library" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/upower/upower/-/archive/v"
				.. version
				.. "/upower-v"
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
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libgudev",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@main/libimobiledevice:dev",
					"zoi:@main/libplist:dev",
					-- upstream's tests (Arch Linux's checkdepends)
					"zoi:@core/python/packaging",
					"zoi:@core/umockdev",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
					"zoi:@main/python/python-dbusmock",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libgudev",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@main/libimobiledevice",
					"zoi:@main/libplist",
				},
				optional = {
					"zoi:@main/usbmuxd:to read the charge of iOS devices",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/upower",
				},
			},
			docs = {},
		},
	},
})

local src = "upower-v" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libupower-glib.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dinstalled_tests=false",
			"-Dgtk-doc=true",
			"-Dman=true",
			"-Dintrospection=enabled",
			"-Didevice=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the staged files.
		main = [[
			meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			# --version asks the running daemon.
			"$ROOT/usr/bin/upower" --help >/dev/null
			test -x "$ROOT/usr/lib/upowerd"
			readelf -d "$ROOT/usr/lib/upowerd" | grep -q 'libimobiledevice'
			test -f "$ROOT/usr/lib/systemd/system/upower.service"
			test -f "$ROOT/etc/UPower/UPower.conf"
			test -s "$ROOT/usr/lib/girepository-1.0/UPowerGlib-1.0.typelib"
			ls "$ROOT"/usr/share/man/man1/upower.1* >/dev/null
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" upower-glib
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion upower-glib)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/UPowerGlib-1.0.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/UPower"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
