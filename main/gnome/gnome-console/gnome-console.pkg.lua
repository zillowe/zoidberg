local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"41c62c1c94f35749df22fe2127fcfec246203172fa413d8a83872b465d1fd64148407985176593aa63196baecdfbffb139888156d317be422e4e00936015a0ea"
local series = version:match("^(%d+)")

-- GNOME Console (kgx), GNOME's terminal emulator, as Arch Linux builds
-- gnome-console: VTE for GTK 4, libadwaita, process tracking with libgtop.
-- Upstream's tests run under a headless mutter on a session bus, as Arch
-- Linux's check(); test() also validates the staged desktop entry,
-- AppStream data and settings schema the way those tests do.

metadata({
	name = "gnome-console",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A simple user-friendly terminal emulator for the GNOME desktop",
	long_description = [[
Console is GNOME's simple terminal, for running commands now and then.

- Has tabs, and an overview of them
- Searches the output
- Marks windows with a color when a command runs as root or on another computer over SSH
- Tells when a command in the background has finished
]],
	website = "https://apps.gnome.org/Console/",
	git = "https://gitlab.gnome.org/GNOME/console",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zander Brown and the GNOME Console contributors",
		website = "https://gitlab.gnome.org/GNOME/console",
	},
	bins = { "kgx" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-console", pacman = "gnome-console", apt = "gnome-console" },
	},
	tags = { "c", "gtk", "terminal", "desktop", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-console/"
					.. series
					.. "/gnome-console-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-console/"
					.. series
					.. "/gnome-console-"
					.. version
					.. ".tar.xz",
			},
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
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgtop:dev",
					"zoi:@main/gnome/vte:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/pcre2",
			"zoi:@main/dconf",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/gnome/libgtop",
			"zoi:@main/gnome/vte:gtk4",
			"zoi:@main/gsettings-desktop-schemas",
			"zoi:@main/pango",
		},
	},
	test = {
		required = {
			-- upstream's tests' session bus and compositor (Arch Linux's
			-- checkdepends)
			"zoi:@core/dbus",
			"zoi:@main/gnome/mutter",
			"zoi:@main/mesa:vulkan-swrast",
		},
	},
})

local src = "gnome-console-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dtests=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux's check(). Mutter and the tests read
	-- the system's schemas, which an install hook compiles; hooks do not run
	-- here. Nor does the one that makes the locales: gtk_test_init() sets
	-- en_US.UTF-8.
	sh.run([[
		localedef -i en_US -f UTF-8 en_US.UTF-8
		glib-compile-schemas /usr/share/glib-2.0/schemas
		export XDG_RUNTIME_DIR="$PWD/runtime-dir"
		mkdir -p -m 700 "$XDG_RUNTIME_DIR"
		dbus-run-session -- mutter --headless --wayland --no-x11 --virtual-monitor 1024x768 -- \
			meson test -C build --print-errorlogs
	]])
	sh.run([[
		test -x "$ROOT/usr/bin/kgx"
		readelf -d "$ROOT/usr/bin/kgx" | grep -q 'libvte-2.91-gtk4'
		readelf -d "$ROOT/usr/bin/kgx" | grep -q 'libgtop-2.0'
		desktop-file-validate "$ROOT/usr/share/applications/org.gnome.Console.desktop"
		appstreamcli validate --no-net --explain "$ROOT/usr/share/metainfo/org.gnome.Console.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/dbus-1/services/org.gnome.Console.service"
		test -f "$ROOT/usr/share/icons/hicolor/scalable/apps/org.gnome.Console.svg"
	]])
	return true
end
