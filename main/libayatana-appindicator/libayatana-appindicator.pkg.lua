local version = ZOI.VERSION or "0.6.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream signs nothing (Arch Linux builds the same
-- tag from git).
local sha512 =
	"e92afc71b767672d271e5b457e902d30122840c4ea30fcbc61a5107be6bcd9c4e5aff2c179dda97dc804414b8850d0fb1733af7c40298b1f1efcfabcdb2b4786"

-- Ayatana Application Indicators (the maintained AppIndicator: a
-- StatusNotifierItem with a DBusMenu, falling back to a GtkStatusIcon), as
-- Arch Linux's libayatana-appindicator: the GTK 3 flavour with its
-- introspection data, Vala bindings and gtk-doc API reference, without
-- the Mono bindings. It is desktop-neutral (KDE Plasma's system tray shows
-- these natively) and needs only GTK 3 and libdbusmenu; uGet
-- (@main/uget) shows its tray icon with it.
-- Upstream's tests need dbus-test-runner (not packaged), and Arch Linux
-- does not run them; test() shows an indicator with a menu on Xvfb and a
-- private session bus instead.
-- Split into main (the library and typelib), dev (headers, .so link,
-- pkg-config file, GIR and Vala API) and docs (the API reference).

metadata({
	name = "libayatana-appindicator",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Ayatana Application Indicators shared library",
	website = "https://github.com/AyatanaIndicators/libayatana-appindicator",
	git = "https://github.com/AyatanaIndicators/libayatana-appindicator",
	license = "LGPL-2.1-only OR LGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Canonical Ltd., Mike Gabriel, Robert Tari and the Ayatana Indicators contributors",
		website = "https://ayatanaindicators.github.io/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libayatana-appindicator3.so" },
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
			libs = { "libayatana-appindicator3.so.1" },
			hints = {
				dnf = "libayatana-appindicator-gtk3",
				pacman = "libayatana-appindicator",
				apt = "libayatana-appindicator3-1",
			},
		},
	},
	tags = { "c", "library", "tray", "indicator", "dbus", "gtk" },
	sources = {
		{
			url = "https://github.com/AyatanaIndicators/libayatana-appindicator/archive/"
				.. version
				.. "/libayatana-appindicator-"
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/libdbusmenu:dev",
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
					"zoi:@main/gnome/gtk3",
					"zoi:@main/libdbusmenu",
					"zoi:@main/libdbusmenu:gtk3",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/libayatana-appindicator",
					"zoi:@main/libdbusmenu:dev",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
			"zoi:@main/python/pygobject",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "libayatana-appindicator-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libayatana-appindicator3.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local doc_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DENABLE_BINDINGS_MONO=OFF",
			"-DENABLE_GTKDOC=ON",
			"-DENABLE_TESTS=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(doc_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(doc_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- An indicator with a menu through the staged typelib, on Xvfb
		-- with a private session bus (no StatusNotifierWatcher runs, so it
		-- falls back to a status icon): its properties read back.
		main = [=[
			test -e "$ROOT/usr/lib/libayatana-appindicator3.so.1"
			# An install hook makes it, which does not run here; GTK needs it to
			# load icons.
			PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export GI_TYPELIB_PATH="$ROOT/usr/lib/girepository-1.0"
			xvfb-run -a -s '-nolisten local' dbus-run-session -- python3 - <<'PY'
import gi
gi.require_version('Gtk', '3.0')
gi.require_version('AyatanaAppIndicator3', '0.1')
from gi.repository import Gtk, GLib, AyatanaAppIndicator3 as AI
ind = AI.Indicator.new('zoi-test', 'network-transmit-receive', AI.IndicatorCategory.APPLICATION_STATUS)
menu = Gtk.Menu()
menu.append(Gtk.MenuItem(label='Zoi'))
menu.show_all()
ind.set_menu(menu)
ind.set_status(AI.IndicatorStatus.ACTIVE)
ind.set_title('Zoi')
loop = GLib.MainLoop()
GLib.timeout_add(300, loop.quit)
loop.run()
assert ind.get_id() == 'zoi-test'
assert ind.get_status() == AI.IndicatorStatus.ACTIVE
assert ind.get_title() == 'Zoi'
assert ind.get_menu() is menu
PY
		]=],
		dev = [[
			test -f "$ROOT/usr/include/libayatana-appindicator3-0.1/libayatana-appindicator/app-indicator.h"
			test -s "$ROOT/usr/share/gir-1.0/AyatanaAppIndicator3-0.1.gir"
			test -s "$ROOT/usr/share/vala/vapi/ayatana-appindicator3-0.1.vapi"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion ayatana-appindicator3-0.1)" = "$VER"
		]],
		docs = [[
			test -s "$ROOT/usr/share/gtk-doc/html/libayatana-appindicator3/index.html"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
