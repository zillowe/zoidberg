local version = ZOI.VERSION or "4.24.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash is GNOME's own checksum file
-- (gtk-4.24.2.sha256sum on download.gnome.org). GNOME publishes no
-- signature for it (Arch Linux builds the git tag, unsigned).
local sha256 = "05561abc25d1b1400136bf79ab68830cb4b053d1922ae97e551b3f19755bf3cb"
local series = version:match("^(%d+%.%d+)")

-- GTK 4, as Arch Linux builds its gtk4 pkgbase: the Wayland, X11 and
-- Broadway backends, the Vulkan and OpenGL renderers (shaders compiled
-- with glslc), the GStreamer media backend, the CUPS and file print
-- backends, cloud providers in the file chooser (libcloudproviders), colour
-- management (colord), search through TinySPARQL, sysprof marks
-- (libsysprof-capture), introspection data, the API reference (gi-docgen)
-- and the manual pages (docutils), built with -DG_DISABLE_CAST_CHECKS as
-- Arch. F16C half-float conversion is probed by the build itself (x86-64
-- only). Arch's settings.ini (Adwaita theme and icons, Adwaita Sans) is
-- installed, and Arch's gtk4-querymodules pacman hook is a Zoi hook
-- (hooks/); the icon caches are refreshed by Zoi's own update-icon-cache
-- hook with this package's gtk-update-icon-cache.
-- Left off as in Arch Linux: the CPDB print backend (cpdb-libs, not
-- packaged either) and AccessKit.
-- Upstream's test suite is built and run as upstream's CI runs its x11
-- setup (Arch Linux runs none): on an Xvfb display with a session bus,
-- without the suites marked failing or flaky and the headless and
-- Broadway-comparison ones; test() also opens a window on the staged
-- Broadway backend.
-- Split as Arch Linux, with the development files apart:
--   main:              the library (with the media and print backends),
--                      typelib, tools, gtk4-broadwayd and the settings
--   dev:               headers, .so link, pkg-config files and GIR
--   demos:             gtk4-demo, gtk4-widget-factory, the node and print
--                      editors (Arch's gtk4-demos)
--   docs:              the API reference (Arch's gtk4-docs)
--   update-icon-cache: gtk4-update-icon-cache, also as
--                      gtk-update-icon-cache for GTK 3 and the icon themes
--                      (Arch's gtk-update-icon-cache)

-- First build: while true, the build goes without @main/gst-plugins-bad
-- (no GStreamer media backend, -Dmedia-gstreamer=disabled) and the
-- package does not pull in @main/xdg-desktop-portal-gtk; both need this
-- package through @main/gnome/gtk3 (whose icon caches come from
-- gtk4:update-icon-cache), a cycle among packages never published before.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = true

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "gtk4",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GObject-based multi-platform GUI toolkit",
	website = "https://www.gtk.org/",
	git = "https://gitlab.gnome.org/GNOME/gtk",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GTK Team",
		website = "https://www.gtk.org/",
	},
	sub_packages = { "main", "dev", "demos", "docs", "update-icon-cache" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"gtk4-broadwayd",
			"gtk4-builder-tool",
			"gtk4-image-tool",
			"gtk4-launch",
			"gtk4-path-tool",
			"gtk4-query-settings",
			"gtk4-rendernode-tool",
		},
		dev = {},
		demos = {
			"gtk4-demo",
			"gtk4-demo-application",
			"gtk4-node-editor",
			"gtk4-print-editor",
			"gtk4-widget-factory",
		},
		docs = {},
		["update-icon-cache"] = { "gtk-update-icon-cache", "gtk4-update-icon-cache" },
	},
	sub_provides = {
		main = { "libgtk-4.so" },
		dev = {},
		demos = {},
		docs = {},
		["update-icon-cache"] = {},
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
			libs = { "libgtk-4.so.1" },
			hints = { dnf = "gtk4", pacman = "gtk4", apt = "libgtk-4-1" },
		},
		dev = {
			hints = { dnf = "gtk4-devel", pacman = "gtk4", apt = "libgtk-4-dev" },
		},
		["update-icon-cache"] = {
			commands = { "gtk-update-icon-cache" },
			hints = { dnf = "gtk-update-icon-cache", pacman = "gtk-update-icon-cache", apt = "gtk-update-icon-cache" },
		},
	},
	tags = { "c", "library", "gui", "toolkit", "gtk", "gnome", "wayland", "vulkan" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gtk/" .. series .. "/gtk-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gtk/" .. series .. "/gtk-" .. version .. ".tar.xz",
			},
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/docbook-xsl",
					"zoi:@core/fontconfig",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/harfbuzz",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libxkbcommon",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- rst2man, for the manual pages.
					"zoi:@core/python/docutils",
					-- glslc, for the Vulkan renderer's shaders.
					"zoi:@core/shaderc",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxdamage:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/colord:dev",
					"zoi:@main/cups:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/libcloudproviders:dev",
					"zoi:@main/gnome/tinysparql:dev",
					"zoi:@main/graphene:dev",
					"zoi:@main/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/libglvnd",
					"zoi:@main/pango:dev",
					"zoi:@main/python/pygobject",
					-- The theme's stylesheets.
					"zoi:@main/sassc",
					-- the GStreamer media backend (gstreamer-player)
					full_build_only("zoi:@main/gst-plugins-bad:dev"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/fontconfig",
					"zoi:@core/fribidi",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libxkbcommon",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xorg/libxdamage",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxinerama",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/xorg/libxrender",
					"zoi:@main/at-spi2-core",
					"zoi:@main/cairo",
					"zoi:@main/colord:libs",
					"zoi:@main/cups:libs",
					"zoi:@main/dconf",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/fonts/adwaita-fonts",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/adwaita-icon-theme",
					"zoi:@main/gnome/gtk4:update-icon-cache",
					"zoi:@main/gnome/libcloudproviders",
					"zoi:@main/gnome/tinysparql",
					"zoi:@main/graphene",
					"zoi:@main/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/iso-codes",
					"zoi:@main/libepoxy",
					"zoi:@main/libglvnd",
					"zoi:@main/librsvg",
					"zoi:@main/pango",
					"zoi:@main/shared-mime-info",
					-- The GStreamer media backend; and, as Arch Linux, the
					-- file chooser and other portals for GTK applications
					-- outside GNOME.
					full_build_only(
						"zoi:@main/gst-plugins-bad:libs",
						"zoi:@main/xdg-desktop-portal-gtk"
					),
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/vulkan-headers",
					"zoi:@main/cairo:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/graphene:dev",
					"zoi:@main/pango:dev",
				},
			},
			demos = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/graphene",
					"zoi:@main/libepoxy",
					"zoi:@main/pango",
				},
			},
			docs = {},
			["update-icon-cache"] = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/librsvg",
				},
			},
		},
	},
	test = {
		required = {
			-- the test suite's session bus and display
			"zoi:@core/dbus",
			-- lavapipe, for the Vulkan renderer's tests.
			"zoi:@main/mesa:vulkan-swrast",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "gtk-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgtk-4.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local demos_files = {
	"usr/bin/gtk4-demo",
	"usr/bin/gtk4-demo-application",
	"usr/bin/gtk4-node-editor",
	"usr/bin/gtk4-print-editor",
	"usr/bin/gtk4-widget-factory",
	"usr/share/applications/org.gtk.Demo4.desktop",
	"usr/share/applications/org.gtk.PrintEditor4.desktop",
	"usr/share/applications/org.gtk.WidgetFactory4.desktop",
	"usr/share/applications/org.gtk.gtk4.NodeEditor.desktop",
	"usr/share/glib-2.0/schemas/org.gtk.Demo4.gschema.xml",
	"usr/share/icons/hicolor/*/apps/org.gtk.Demo4*",
	"usr/share/icons/hicolor/*/apps/org.gtk.PrintEditor4*",
	"usr/share/icons/hicolor/*/apps/org.gtk.WidgetFactory4*",
	"usr/share/icons/hicolor/*/apps/org.gtk.gtk4.NodeEditor*",
	"usr/share/man/man1/gtk4-demo.1*",
	"usr/share/man/man1/gtk4-demo-application.1*",
	"usr/share/man/man1/gtk4-node-editor.1*",
	"usr/share/man/man1/gtk4-widget-factory.1*",
	"usr/share/metainfo/org.gtk.Demo4.appdata.xml",
	"usr/share/metainfo/org.gtk.PrintEditor4.appdata.xml",
	"usr/share/metainfo/org.gtk.WidgetFactory4.appdata.xml",
	"usr/share/metainfo/org.gtk.gtk4.NodeEditor.appdata.xml",
}
local docs_files = { "usr/share/doc" }
local guic_files = {
	"usr/bin/gtk4-update-icon-cache",
	"usr/share/man/man1/gtk4-update-icon-cache.1*",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-Fix-the-documentation-checks-and-the-udmabuf-suite.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run([[export CFLAGS="${CFLAGS:-} -DG_DISABLE_CAST_CHECKS"
			meson setup "$SRC" build \
				--prefix=/usr --libdir=lib --libexecdir=lib --sbindir=bin \
				--buildtype=plain --auto-features=enabled --wrap-mode=nodownload \
				-Db_pie=true \
				-Dbroadway-backend=true \
				-Dcloudproviders=enabled \
				-Dcolord=enabled \
				-Dmedia-gstreamer="$MEDIA_GSTREAMER" \
				-Ddocumentation=true \
				-Dman-pages=true \
				-Dsysprof=enabled \
				-Dtracker=enabled \
				-Dprint-cpdb=disabled \
				-Daccesskit=disabled \
				-Dbuild-testsuite=true \
				-Dbuild-tests=false
		]], {
			SRC = src,
			MEDIA_GSTREAMER = first_build and "disabled" or "enabled",
		})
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
		files.remove(guic_files)
		-- Arch Linux's defaults.
		sh.run([[
			install -Dm644 /dev/stdin "$ROOT/usr/share/gtk-4.0/settings.ini" <<'END'
[Settings]
gtk-icon-theme-name = Adwaita
gtk-theme-name = Adwaita
gtk-font-name = Adwaita Sans 11
END
		]])
		zcp("${pkgluadir}/hooks/gtk4-querymodules.hook.yaml", "${pkgstore}/hooks/gtk4-querymodules.hook.yaml")
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "demos" then
		files.keep(demos_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	elseif sub == "update-icon-cache" then
		files.keep(guic_files)
		-- As Arch Linux: also under GTK 3's name, which the icon themes and
		-- Zoi's update-icon-cache hook call.
		sh.run([[
			ln -s gtk4-update-icon-cache "$ROOT/usr/bin/gtk-update-icon-cache"
			cd "$ROOT/usr/share/man/man1"
			for m in gtk4-update-icon-cache.1*; do ln -s "$m" "gtk-update-icon-cache.1${m#gtk4-update-icon-cache.1}"; done
		]])
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test suite (upstream CI's x11 setup); then the staged
		-- library: a window with a label and a button is shown on a
		-- Broadway display served by the staged gtk4-broadwayd, and its
		-- widget tree is checked; a render node is rendered to a PNG with
		-- gtk4-rendernode-tool; then the tools.
		main = [[
			# Install hooks make the locales and the MIME database, which do
			# not run here. The tests set the locale en_US.UTF-8.
			localedef -i en_US -f UTF-8 en_US.UTF-8
			PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
			# needs-udmabuf: containers have no /dev/udmabuf. The other
			# suites are those upstream's CI leaves out. The output of the
			# 9000 tests goes to a file; what failed is shown.
			suite() {
				local rc=0
				GTK_A11Y=none dbus-run-session -- xvfb-run -a -s '-screen 0 1024x768x24 -noreset' \
					meson test -C build --print-errorlogs --timeout-multiplier 4 --setup=x11 \
						--no-suite failing --no-suite x11_failing --no-suite flaky \
						--no-suite headless --no-suite gsk-compare-broadway \
						--no-suite needs-udmabuf "$@" > tests.log 2>&1 || rc=$?
				[ "$rc" = 0 ] || awk '/^ *[0-9]+\/[0-9]+ /{ show = / (FAIL|ERROR|TIMEOUT|UNEXPECTEDPASS) /; n = 0 }
					show && n++ < 40 { print substr($0, 1, 300) }' tests.log | head -c 500000
				grep -E '^ *[0-9]+/[0-9]+ .* (FAIL|ERROR|TIMEOUT|UNEXPECTEDPASS) ' tests.log |
					sed -E 's/^ *[0-9]+\/[0-9]+ .* - gtk://; s/ +/ /g' | sort -u > failed-tests.txt || :
				echo "Failed tests: $(wc -l < failed-tests.txt)"
				cut -c1-150 failed-tests.txt
				tail -n 12 tests.log
				return "$rc"
			}
			# clipboard-x11 is a race, and upstream has dropped it since.
			# The references of the two text tests were made with an older
			# Pango and fontconfig (upstream renewed them after 4.24.2,
			# commit 44a202ec7). Mesa's software Vulkan driver crashes in
			# the one globals-stress test.
			leave_out=(
				--exclude clipboard-x11
				--exclude 'svg renderer text-decorations-galore.svg'
				--exclude 'svg renderer text-text-03-b.svg'
				--exclude 'compare vulkan globals-stress mask'
			)
			# These two load SVG images, which gdk-pixbuf reads with
			# librsvg's loader or glycin.
			printf '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8"/>' > svg-test.svg
			gdk-pixbuf-csource svg-test.svg > svg-test.h ||
				leave_out+=(--exclude builderparser --exclude 'reftest data-url.ui')
			echo "Left out: ${leave_out[*]}"
			suite --exclude image "${leave_out[@]}"
			# One of its broken images claims 8 GB, which is only ever used
			# when Meson has malloc fill what it returns.
			MALLOC_PERTURB_=0 suite image
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libgtk-4.so.1"
			test -s "$ROOT/usr/lib/girepository-1.0/Gtk-4.0.typelib"
			# The media and print backends are part of the library now.
			if [ "$FIRST_BUILD" = 0 ]; then
				readelf -d "$ROOT/usr/lib/libgtk-4.so.1" | grep -q 'libgstplay'
			fi
			for l in libtinysparql-3.0 libcloudproviders libvulkan libcolord libcups; do
				readelf -d "$ROOT/usr/lib/libgtk-4.so.1" | grep -q "$l"
			done
			grep -q 'Adwaita Sans' "$ROOT/usr/share/gtk-4.0/settings.ini"
			ls "$ROOT"/usr/share/man/man1/gtk4-builder-tool.1* >/dev/null
			test ! -e "$ROOT/usr/bin/gtk4-demo"
			cat > gtk4-test.c <<'EOF'
#include <gtk/gtk.h>
#include <string.h>
static gboolean done;
static gboolean quit(gpointer data) { done = TRUE; return G_SOURCE_REMOVE; }
int main(void) {
	if (!gtk_init_check()) return 1;
	if (strcmp(G_OBJECT_TYPE_NAME(gdk_display_get_default()), "GdkBroadwayDisplay") != 0) return 2;
	GtkWidget *w = gtk_window_new();
	GtkWidget *box = gtk_box_new(GTK_ORIENTATION_VERTICAL, 4);
	GtkWidget *label = gtk_label_new("Zoi");
	gtk_box_append(GTK_BOX(box), label);
	gtk_box_append(GTK_BOX(box), gtk_button_new_with_label("OK"));
	gtk_window_set_child(GTK_WINDOW(w), box);
	gtk_window_present(GTK_WINDOW(w));
	g_timeout_add(300, quit, NULL);
	while (!done) g_main_context_iteration(NULL, TRUE);
	if (!gtk_widget_get_mapped(label)) return 3;
	if (gtk_widget_get_first_child(box) != label) return 4;
	gtk_window_destroy(GTK_WINDOW(w));
	return 0;
}
EOF
			cc -o gtk4-test gtk4-test.c -Ibuild -Ibuild/gtk -Ibuild/gdk -I"$SRC" \
				-L"$ROOT/usr/lib" -l:libgtk-4.so.1 \
				$(pkg-config --cflags --libs pango cairo gdk-pixbuf-2.0 graphene-gobject-1.0 gio-2.0 vulkan)
			export XDG_RUNTIME_DIR="$PWD/broadway-run"
			mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			"$ROOT/usr/bin/gtk4-broadwayd" :7 & bpid=$!
			trap 'kill $bpid 2>/dev/null' EXIT
			sleep 1
			GDK_BACKEND=broadway BROADWAY_DISPLAY=:7 ./gtk4-test
			cat > gtk4-test.node <<'EOF'
color { bounds: 0 0 8 8; color: rgb(255,0,0); }
EOF
			GDK_BACKEND=broadway BROADWAY_DISPLAY=:7 GSK_RENDERER=cairo \
				"$ROOT/usr/bin/gtk4-rendernode-tool" render gtk4-test.node gtk4-test.png
			test -s gtk4-test.png
		]],
		dev = [[
			test -f "$ROOT/usr/include/gtk-4.0/gtk/gtk.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gtk4)" = "$VER"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists gtk4-wayland gtk4-x11 gtk4-broadway
			test -s "$ROOT/usr/share/gir-1.0/Gtk-4.0.gir"
		]],
		demos = [[test -x "$ROOT/usr/bin/gtk4-demo" && test -x "$ROOT/usr/bin/gtk4-widget-factory"]],
		docs = [[test -s "$ROOT/usr/share/doc/gtk4/index.html"]],
		-- The staged tool writes a cache for a small icon theme.
		["update-icon-cache"] = [[
			mkdir -p theme/16x16/apps
			printf '[Icon Theme]\nName=T\nDirectories=16x16/apps\n[16x16/apps]\nSize=16\n' > theme/index.theme
			printf '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"/>' > theme/16x16/apps/zoi.svg
			"$ROOT/usr/bin/gtk-update-icon-cache" -f -q theme
			test -s theme/icon-theme.cache
			grep -q zoi theme/icon-theme.cache
			ls "$ROOT"/usr/share/man/man1/gtk-update-icon-cache.1* >/dev/null
		]],
	}
	sh.run(checks[sub], {
		SRC = src,
		VER = version,
		FIRST_BUILD = first_build and "1" or "0",
	})
	return true
end
