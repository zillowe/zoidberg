local version = ZOI.VERSION or "1.10.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"2c47fecd93f3ebd6dc091adea139a3bad76a6817617090eb7e937f303589e52b4548dde003b0e8ad33d13bce945084ec253733ecf4e935db30a8c87955d29fa7"
local series = version:match("^(%d+%.%d+)")

-- GNOME's adaptive widgets and style for GTK 4 applications, built as Arch
-- Linux's libadwaita pkgbase: the stylesheets compiled with sassc, the
-- About dialog's release notes through ministream, introspection data, the
-- Vala API and the API reference (gi-docgen).
-- Upstream's tests run in a headless Weston, as Arch Linux's check();
-- test() also shows an AdwApplicationWindow on GTK's Broadway backend.
-- Split as Arch Linux, with the development files apart:
--   main:  the library and typelib
--   dev:   headers, .so link, pkg-config file, GIR and vapi
--   demos: adwaita-1-demo (Arch's libadwaita-demos)
--   docs:  the API reference (Arch's libadwaita-docs)

metadata({
	name = "libadwaita",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Building blocks for modern adaptive GNOME applications",
	screenshots = {
		{ url = "https://gitlab.gnome.org/GNOME/libadwaita/-/raw/1.10.0/demo/data/screenshots/screenshot.png", caption = "Adwaita Demo" },
	},
	website = "https://gnome.pages.gitlab.gnome.org/libadwaita/",
	git = "https://gitlab.gnome.org/GNOME/libadwaita",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alice Mikhaylenko, Adrien Plazas and the libadwaita contributors",
		website = "https://gitlab.gnome.org/GNOME/libadwaita",
	},
	sub_packages = { "main", "dev", "demos", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		demos = { "adwaita-1-demo" },
		docs = {},
	},
	sub_provides = {
		main = { "libadwaita-1.so" },
		dev = {},
		demos = {},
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
			libs = { "libadwaita-1.so.0" },
			hints = { dnf = "libadwaita", pacman = "libadwaita", apt = "libadwaita-1-0" },
		},
	},
	tags = { "c", "library", "gui", "gtk", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libadwaita/" .. series .. "/libadwaita-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libadwaita/" .. series .. "/libadwaita-" .. version .. ".tar.xz",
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
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/ministream:dev",
					"zoi:@main/graphene:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/sassc",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fribidi",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/ministream",
					"zoi:@main/graphene",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita",
					-- libadwaita-1.pc requires it.
					"zoi:@main/gnome/ministream:dev",
				},
			},
			demos = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- gtk4-broadwayd.
			"zoi:@main/gnome/gtk4",
			-- upstream's tests' compositor (Arch Linux's checkdepends)
			"zoi:@main/weston",
		},
	},
})

local src = "libadwaita-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libadwaita-1.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local demos_files = {
	"usr/bin/adwaita-1-demo",
	"usr/share/applications/org.gnome.Adwaita1.Demo.desktop",
	"usr/share/icons/hicolor/*/apps/org.gnome.Adwaita1.Demo*",
	"usr/share/metainfo/org.gnome.Adwaita1.Demo.metainfo.xml",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocumentation=true", "-Dtests=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[meson install -C build --no-rebuild --destdir "$ROOT"]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(demos_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "demos" then
		files.keep(demos_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests in a headless Weston (Arch Linux's check());
		-- then the staged library: an AdwApplicationWindow with a toolbar
		-- view and a status page is shown on a Broadway display, and the
		-- style manager is up.
		main = [[
			# An install hook makes the locales, which does not run here;
			# gtk_test_init() sets en_US.UTF-8.
			localedef -i en_US -f UTF-8 en_US.UTF-8
			(
				export XDG_RUNTIME_DIR="$PWD/runtime-dir"
				mkdir -p -m 700 "$XDG_RUNTIME_DIR"
				export WAYLAND_DISPLAY="wl-zoi-$$"
				weston --backend=headless --socket="$WAYLAND_DISPLAY" --idle-time=0 &
				weston_pid=$!
				trap 'kill "$weston_pid"; wait' EXIT
				for i in $(seq 50); do test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" && break; sleep 0.2; done
				meson test -C build --print-errorlogs
			)
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libadwaita-1.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/Adw-1.typelib"
			readelf -d "$ROOT/usr/lib/libadwaita-1.so.0" | grep -q 'libministream'
			cat > adw-test.c <<'EOF'
#include <adwaita.h>
static int status = 10;
static gboolean quit(gpointer app) { g_application_quit(app); return G_SOURCE_REMOVE; }
static void activate(GtkApplication *app) {
	GtkWidget *w = adw_application_window_new(app);
	GtkWidget *view = adw_toolbar_view_new();
	adw_toolbar_view_add_top_bar(ADW_TOOLBAR_VIEW(view), adw_header_bar_new());
	GtkWidget *page = adw_status_page_new();
	adw_status_page_set_title(ADW_STATUS_PAGE(page), "Zoi");
	adw_toolbar_view_set_content(ADW_TOOLBAR_VIEW(view), page);
	adw_application_window_set_content(ADW_APPLICATION_WINDOW(w), view);
	gtk_window_present(GTK_WINDOW(w));
	status = adw_style_manager_get_default() != NULL && gtk_widget_get_visible(page) ? 0 : 11;
	g_timeout_add(300, quit, app);
}
int main(int argc, char **argv) {
	AdwApplication *app = adw_application_new("org.example.ZoiTest", G_APPLICATION_NON_UNIQUE);
	g_signal_connect(app, "activate", G_CALLBACK(activate), NULL);
	int r = g_application_run(G_APPLICATION(app), argc, argv);
	g_object_unref(app);
	return r != 0 ? r : status;
}
EOF
			cc -o adw-test adw-test.c -I"$SRC/src" -Ibuild/src -L"$ROOT/usr/lib" -l:libadwaita-1.so.0 \
				$(pkg-config --cflags --libs gtk4)
			export XDG_RUNTIME_DIR="$PWD/broadway-run"
			mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			gtk4-broadwayd :8 & bpid=$!
			trap 'kill $bpid 2>/dev/null' EXIT
			sleep 1
			GDK_BACKEND=broadway BROADWAY_DISPLAY=:8 GSETTINGS_BACKEND=memory ./adw-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/libadwaita-1/adwaita.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libadwaita-1)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Adw-1.gir"
			test -f "$ROOT/usr/share/vala/vapi/libadwaita-1.vapi"
		]],
		demos = [[test -x "$ROOT/usr/bin/adwaita-1-demo"]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
