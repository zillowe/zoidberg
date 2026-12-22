local version = ZOI.VERSION or "51.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"052f751a9dd8f533bf0c003310757a99d954810fa5d0770454ff0a617d4d97d221c68c98325c4c5db0e778561051f20da89dd56632ef7b42b39b16fed53c867e"
local series = version:match("^(%d+)")

-- GNOME System Monitor, as Arch Linux builds gnome-system-monitor: gtkmm 4,
-- libgtop, systemd unit and session information (libsystemd), the polkit
-- helpers that renice, kill and set the affinity of other users' processes,
-- and the user help. (Arch Linux lists catch2 as a build dependency; 51.1
-- does not use it.)

metadata({
	name = "gnome-system-monitor",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "View current processes and monitor system state",
	website = "https://apps.gnome.org/SystemMonitor/",
	git = "https://gitlab.gnome.org/GNOME/gnome-system-monitor",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME System Monitor contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-system-monitor",
	},
	bins = { "gnome-system-monitor" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-system-monitor", pacman = "gnome-system-monitor", apt = "gnome-system-monitor" },
	},
	tags = { "c++", "gtk", "monitoring", "process", "desktop", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-system-monitor/"
					.. series
					.. "/gnome-system-monitor-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-system-monitor/"
					.. series
					.. "/gnome-system-monitor-"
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
					"zoi:@core/itstool",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gnome/glibmm-2.68:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/gtkmm-4.0:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libgtop:dev",
					"zoi:@main/librsvg:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/polkit",
			"zoi:@core/systemd:libs",
			"zoi:@main/cairo",
			"zoi:@main/dconf",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/glibmm-2.68",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/gtkmm-4.0",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/gnome/libgtop",
			"zoi:@main/gnome/libsigc-3.0",
			"zoi:@main/graphene",
			"zoi:@main/librsvg",
			"zoi:@main/pango",
		},
	},
})

local src = "gnome-system-monitor-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dsystemd=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the cgroup parser and the
	-- desktop entry and AppStream checks), then the staged files.
	meson.test("build")
	sh.run([[
		bin="$ROOT/usr/bin/gnome-system-monitor"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libgtkmm-4.0'
		readelf -d "$bin" | grep -q 'libgtop-2.0'
		readelf -d "$bin" | grep -q 'libsystemd'
		for c in renice kill taskset; do
			test -x "$ROOT/usr/lib/gnome-system-monitor/gsm-$c"
		done
		grep -q 'org.gnome.gnome-system-monitor.kill' \
			"$ROOT/usr/share/polkit-1/actions/org.gnome.gnome-system-monitor.policy"
		test -f "$ROOT/usr/share/applications/org.gnome.SystemMonitor.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.SystemMonitor.metainfo.xml"
		test -f "$ROOT/usr/share/help/C/gnome-system-monitor/index.page"
	]])
	return true
end
