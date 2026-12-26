local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file and Alpine
-- Linux's sha512sums. Arch Linux builds the same release from the git tag.
-- Qt does not sign its tarballs.
local sha512 =
	"c37e2ee4d20ca27b0bf9f3143429148f4afe355bf480cbcc69bd74d1f0c6f65374c08ee3857a703f5090ebd6498dcf9954e0cda7bdee02f83c373c8dccd31cec"
local x86 = SYSTEM.ARCH == "amd64"

-- As Arch Linux builds its qt6-base pkgbase (RelWithDebInfo with LTO,
-- Arch's directory layout: tools in /usr/lib/qt6, user tools in
-- /usr/lib/qt6/bin with *6 links in /usr/bin, headers in /usr/include/qt6,
-- mkspecs, metatypes and module descriptions under /usr/lib/qt6). System
-- libraries throughout: zlib, zstd, Brotli, PCRE2, ICU, double-conversion,
-- libb2, md4c, HarfBuzz, FreeType, Fontconfig, libpng, libjpeg-turbo,
-- SQLite, OpenSSL (linked), libproxy, D-Bus, GLib, journald, liburing,
-- libinput, mtdev, tslib, xkbcommon, CUPS and GSSAPI (Kerberos). OpenGL
-- (desktop and ES, EGL, through libglvnd), Vulkan, xcb (with XInput),
-- Wayland (QtWaylandClient and the wayland platform), EGLFS/KMS and
-- linuxfb, and QGraphicsFrameCapture through RenderDoc (its in-application
-- API header, @main/renderdoc:dev; the library is loaded at run time when
-- RenderDoc is installed). Arch Linux's patches: qmake uses the build
-- flags of the environment and does not strip, and upstream's fix for the
-- QLineEdit completer regression of 6.12.1 (QTBUG-151991).
--
-- Split as Fedora splits it, so qt6-base itself pulls in neither GTK nor
-- the database clients:
--   main:  the libraries, plugins and tools
--   dev:   headers, .so links, CMake packages, pkg-config files, mkspecs,
--          metatypes, module descriptions and the static helper modules
--   gtk3:  the GTK 3 platform theme (Arch Linux ships it in qt6-base)
--   mysql, psql, odbc, ibase: the MariaDB/MySQL, PostgreSQL, ODBC and
--          Firebird/InterBase (libfbclient) SQL drivers
--   xcb-private-headers: the xcb platform's private headers (Arch Linux's
--          qt6-xcb-private-headers)
-- Each plugin sub-package carries its plugin's CMake package.
-- qt6-translations (Arch Linux's dependency) is optional here: it is built
-- with qt6-tools, which needs qt6-base.

metadata({
	name = "base",
	repo = "main/kde/qt6",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A cross-platform application and UI framework",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtbase",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company and the Qt Project",
		website = "https://www.qt.io",
	},
	sub_packages = { "main", "dev", "gtk3", "mysql", "psql", "odbc", "ibase", "xcb-private-headers" },
	main_subs = { "main" },
	sub_bins = {
		main = { "qmake6", "androiddeployqt6", "harmonydeployqt6", "wasmdeployqt6" },
		dev = {},
		gtk3 = {},
		mysql = {},
		psql = {},
		odbc = {},
		ibase = {},
		["xcb-private-headers"] = {},
	},
	sub_provides = {
		main = {
			"libQt6Concurrent.so",
			"libQt6Core.so",
			"libQt6DBus.so",
			"libQt6EglFSDeviceIntegration.so",
			"libQt6EglFsKmsGbmSupport.so",
			"libQt6EglFsKmsSupport.so",
			"libQt6Gui.so",
			"libQt6Network.so",
			"libQt6OpenGL.so",
			"libQt6OpenGLWidgets.so",
			"libQt6PrintSupport.so",
			"libQt6Sql.so",
			"libQt6Test.so",
			"libQt6WaylandClient.so",
			"libQt6Widgets.so",
			"libQt6WlShellIntegration.so",
			"libQt6XcbQpa.so",
			"libQt6Xml.so",
		},
		dev = {},
		gtk3 = {},
		mysql = {},
		psql = {},
		odbc = {},
		ibase = {},
		["xcb-private-headers"] = {},
	},
	replaces = { "@main/kde/qt6-base<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- QtCore, QtGui and QtWidgets with LTO: the largest runner.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6Core.so.6", "libQt6Gui.so.6", "libQt6Widgets.so.6" },
			hints = { dnf = "qt6-qtbase", pacman = "qt6-base", apt = "libqt6core6" },
		},
		gtk3 = {
			files = { "/usr/lib/qt6/plugins/platformthemes/libqgtk3.so" },
			hints = { dnf = "qt6-qtbase-gui", pacman = "qt6-base" },
		},
		mysql = {
			files = { "/usr/lib/qt6/plugins/sqldrivers/libqsqlmysql.so" },
			hints = { dnf = "qt6-qtbase-mysql", pacman = "qt6-base" },
		},
		psql = {
			files = { "/usr/lib/qt6/plugins/sqldrivers/libqsqlpsql.so" },
			hints = { dnf = "qt6-qtbase-postgresql", pacman = "qt6-base" },
		},
		odbc = {
			files = { "/usr/lib/qt6/plugins/sqldrivers/libqsqlodbc.so" },
			hints = { dnf = "qt6-qtbase-odbc", pacman = "qt6-base" },
		},
		ibase = {
			files = { "/usr/lib/qt6/plugins/sqldrivers/libqsqlibase.so" },
			hints = { dnf = "qt6-qtbase-ibase", pacman = "qt6-base" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "gui", "framework" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtbase-everywhere-src-"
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
					"zoi:@core/brotli:dev",
					"zoi:@core/cmake",
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/harfbuzz",
					"zoi:@core/icu",
					"zoi:@core/krb5",
					"zoi:@core/libdrm",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/liburing",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/libpng",
					"zoi:@core/mariadb-connector-c",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pcre2",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/postgresql:libs",
					"zoi:@core/sqlite",
					"zoi:@core/systemd:libs",
					"zoi:@core/unixodbc",
					"zoi:@core/vulkan-headers",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libice:dev",
					"zoi:@core/xorg/libsm:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/xcb-util:dev",
					"zoi:@core/xorg/xcb-util-cursor:dev",
					"zoi:@core/xorg/xcb-util-image:dev",
					"zoi:@core/xorg/xcb-util-keysyms:dev",
					"zoi:@core/xorg/xcb-util-renderutil:dev",
					"zoi:@core/xorg/xcb-util-wm:dev",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/cups:dev",
					"zoi:@main/double-conversion:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/libb2:dev",
					"zoi:@main/libfbclient:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/libinput",
					"zoi:@main/libproxy:dev",
					"zoi:@main/md4c:dev",
					"zoi:@main/mesa",
					"zoi:@main/mtdev",
					"zoi:@main/renderdoc:dev",
					"zoi:@main/tslib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/brotli:libs",
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/icu",
					"zoi:@core/krb5",
					"zoi:@core/libdrm",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/liburing",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/libpng",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/sqlite",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libice",
					"zoi:@core/xorg/libsm",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/xcb-util-cursor",
					"zoi:@core/xorg/xcb-util-image",
					"zoi:@core/xorg/xcb-util-keysyms",
					"zoi:@core/xorg/xcb-util-renderutil",
					"zoi:@core/xorg/xcb-util-wm",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/cups:libs",
					"zoi:@main/double-conversion",
					"zoi:@main/libb2",
					"zoi:@main/libglvnd",
					"zoi:@main/libinput",
					"zoi:@main/libproxy",
					"zoi:@main/md4c",
					"zoi:@main/mesa",
					"zoi:@main/mtdev",
					"zoi:@main/shared-mime-info",
					"zoi:@main/tslib",
					"zoi:@main/xdg-utils",
				},
				optional = {
					"zoi:@main/kde/qt6/translations: translations of Qt's own strings",
					"zoi:@main/kde/qt6/base:gtk3: GTK 3 platform theme",
					"zoi:@main/kde/qt6/base:mysql: MariaDB/MySQL SQL driver",
					"zoi:@main/kde/qt6/base:psql: PostgreSQL SQL driver",
					"zoi:@main/kde/qt6/base:odbc: ODBC SQL driver",
					"zoi:@main/kde/qt6/base:ibase: Firebird/InterBase SQL driver",
					"zoi:@main/renderdoc: frame capture with QGraphicsFrameCapture",
					"zoi:@core/perl: for syncqt",
				},
			},
			dev = {
				required = {
					"zoi:@core/vulkan-headers",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/libglvnd",
				},
			},
			gtk3 = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/pango",
				},
			},
			mysql = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/mariadb-connector-c",
					"zoi:@main/kde/qt6/base",
				},
			},
			psql = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/postgresql:libs",
					"zoi:@main/kde/qt6/base",
				},
			},
			odbc = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/unixodbc",
					"zoi:@main/kde/qt6/base",
				},
			},
			ibase = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/libfbclient",
				},
			},
			["xcb-private-headers"] = {
				required = {
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
})

local src = "qtbase-everywhere-src-" .. version
local dev_files = {
	"usr/include/qt6",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/qt6/metatypes",
	"usr/lib/qt6/mkspecs",
	"usr/lib/qt6/modules",
	"usr/lib/libQt6*.so",
	"usr/lib/libQt6*.prl",
	"usr/lib/libQt6*.a",
}
-- Each plugin sub-package: the plugin and its CMake package.
local plugin_files = {
	gtk3 = {
		"usr/lib/qt6/plugins/platformthemes/libqgtk3.so",
		"usr/lib/cmake/Qt6Gui/Qt6QGtk3ThemePlugin*.cmake",
	},
	mysql = {
		"usr/lib/qt6/plugins/sqldrivers/libqsqlmysql.so",
		"usr/lib/cmake/Qt6Sql/Qt6QMYSQLDriverPlugin*.cmake",
	},
	psql = {
		"usr/lib/qt6/plugins/sqldrivers/libqsqlpsql.so",
		"usr/lib/cmake/Qt6Sql/Qt6QPSQLDriverPlugin*.cmake",
	},
	odbc = {
		"usr/lib/qt6/plugins/sqldrivers/libqsqlodbc.so",
		"usr/lib/cmake/Qt6Sql/Qt6QODBCDriverPlugin*.cmake",
	},
	ibase = {
		"usr/lib/qt6/plugins/sqldrivers/libqsqlibase.so",
		"usr/lib/cmake/Qt6Sql/Qt6QIBaseDriverPlugin*.cmake",
	},
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			"-DINSTALL_BINDIR=lib/qt6/bin",
			"-DINSTALL_PUBLICBINDIR=bin",
			"-DINSTALL_LIBEXECDIR=lib/qt6",
			"-DINSTALL_DOCDIR=share/doc/qt6",
			"-DINSTALL_ARCHDATADIR=lib/qt6",
			"-DINSTALL_DATADIR=share/qt6",
			"-DINSTALL_INCLUDEDIR=include/qt6",
			"-DINSTALL_MKSPECSDIR=lib/qt6/mkspecs",
			"-DINSTALL_EXAMPLESDIR=share/doc/qt6/examples",
			"-DFEATURE_journald=ON",
			"-DFEATURE_libproxy=ON",
			"-DFEATURE_openssl_linked=ON",
			"-DFEATURE_system_sqlite=ON",
			"-DFEATURE_system_xcb_xinput=ON",
			-- Arch Linux turns it off where the toolchain lacks support.
			"-DFEATURE_no_direct_extern_access=" .. (x86 and "ON" or "OFF"),
			-- shared-mime-info's database instead of a built-in copy
			"-DFEATURE_mimetype_database=OFF",
			"-DFEATURE_gtk3=ON",
			"-DFEATURE_sql_mysql=ON",
			"-DFEATURE_sql_psql=ON",
			"-DFEATURE_sql_odbc=ON",
			"-DFEATURE_sql_ibase=ON",
			-- Fails the configure step if RenderDoc's header is missing.
			"-DFEATURE_graphicsframecapture=ON",
			"-DCMAKE_INTERPROCEDURAL_OPTIMIZATION=ON",
			"-DCMAKE_MESSAGE_LOG_LEVEL=STATUS",
		})
		cmake.build("build")
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-base" or ("qt6-base-" .. sub)
	sh.run(
		[[install -Dm644 "$SRC"/LICENSES/* -t "$ROOT/usr/share/licenses/$DIR"]],
		{ SRC = src, DIR = dir }
	)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "xcb-private-headers" then
		-- Arch Linux's qt6-xcb-private-headers, from the source tree.
		sh.run(
			[[
			d="$ROOT/usr/include/qt6xcb-private"
			install -d "$d/gl_integrations"
			cp "$SRC"/src/plugins/platforms/xcb/*.h "$d/"
			cp "$SRC"/src/plugins/platforms/xcb/gl_integrations/*.h "$d/gl_integrations/"
		]],
			{ SRC = src }
		)
		licenses(sub)
		return
	end

	cmake.install("build")
	if sub == "main" then
		for _, paths in pairs(plugin_files) do
			files.remove(paths)
		end
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
		for _, paths in pairs(plugin_files) do
			files.remove({ paths[2] })
		end
	else
		files.keep(plugin_files[sub])
	end
	licenses(sub)
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged tools report the version and Arch Linux's layout; the
		-- libraries link the system libraries; the platform plugins are
		-- there and the split-off ones are not.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib" QT_QPA_PLATFORM=offscreen
			test "$("$ROOT/usr/lib/qt6/bin/qtpaths6" --qt-version)" = "$VER"
			"$ROOT/usr/lib/qt6/bin/qmake6" -query QT_INSTALL_LIBEXECS | grep -q '/usr/lib/qt6$'
			"$ROOT/usr/lib/qt6/bin/qmake6" -query QT_INSTALL_HEADERS | grep -q '/usr/include/qt6$'
			test -L "$ROOT/usr/bin/qmake6"
			for t in moc rcc uic qlalr syncqt qtwaylandscanner; do test -x "$ROOT/usr/lib/qt6/$t"; done
			"$ROOT/usr/lib/qt6/moc" --version | grep -q "$VER"
			core="$ROOT/usr/lib/libQt6Core.so.6"
			for l in libicuuc libdouble-conversion libb2 libzstd libpcre2-16; do
				readelf -d "$core" | grep -q "$l"
			done
			readelf -d "$ROOT/usr/lib/libQt6Gui.so.6" | grep -q 'libmd4c'
			readelf -d "$ROOT/usr/lib/libQt6Gui.so.6" | grep -q 'libharfbuzz'
			readelf -d "$ROOT/usr/lib/libQt6Network.so.6" | grep -q 'libgssapi_krb5'
			p="$ROOT/usr/lib/qt6/plugins"
			for f in platforms/libqxcb.so platforms/libqwayland.so platforms/libqoffscreen.so \
				platformthemes/libqxdgdesktopportal.so sqldrivers/libqsqlite.so \
				printsupport/libcupsprintersupport.so tls/libqopensslbackend.so; do
				test -f "$p/$f"
			done
			test ! -e "$p/platformthemes/libqgtk3.so"
			test ! -e "$p/sqldrivers/libqsqlmysql.so"
			test ! -e "$p/sqldrivers/libqsqlibase.so"
			grep -aq 'RENDERDOC_GetAPI' "$ROOT/usr/lib/libQt6Gui.so.6"
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtCore/QObject"
			test -f "$ROOT/usr/lib/cmake/Qt6/qt.toolchain.cmake"
			test -f "$ROOT/usr/lib/cmake/Qt6Core/Qt6CoreConfig.cmake"
			test -L "$ROOT/usr/lib/libQt6Core.so"
			test -f "$ROOT/usr/lib/qt6/mkspecs/linux-g++/qmake.conf"
			test -f "$ROOT/usr/lib/qt6/metatypes/qt6core_metatypes.json"
			test -f "$ROOT/usr/lib/qt6/modules/Core.json"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6Core)" = "$VER"
			test ! -e "$ROOT/usr/lib/cmake/Qt6Gui/Qt6QGtk3ThemePluginConfig.cmake"
			test ! -e "$ROOT/usr/lib/cmake/Qt6Sql/Qt6QMYSQLDriverPluginConfig.cmake"
			test ! -e "$ROOT/usr/lib/cmake/Qt6Sql/Qt6QIBaseDriverPluginConfig.cmake"
			grep -q 'QT_FEATURE_graphicsframecapture 1' \
				"$ROOT/usr/include/qt6/QtGui/$VER/QtGui/private/qtgui-config_p.h"
		]],
		gtk3 = [[
			readelf -d "$ROOT/usr/lib/qt6/plugins/platformthemes/libqgtk3.so" | grep -q 'libgtk-3'
			test -f "$ROOT/usr/lib/cmake/Qt6Gui/Qt6QGtk3ThemePluginConfig.cmake"
		]],
		mysql = [[
			readelf -d "$ROOT/usr/lib/qt6/plugins/sqldrivers/libqsqlmysql.so" | grep -q 'libmariadb'
			test -f "$ROOT/usr/lib/cmake/Qt6Sql/Qt6QMYSQLDriverPluginConfig.cmake"
		]],
		psql = [[
			readelf -d "$ROOT/usr/lib/qt6/plugins/sqldrivers/libqsqlpsql.so" | grep -q 'libpq'
			test -f "$ROOT/usr/lib/cmake/Qt6Sql/Qt6QPSQLDriverPluginConfig.cmake"
		]],
		odbc = [[
			readelf -d "$ROOT/usr/lib/qt6/plugins/sqldrivers/libqsqlodbc.so" | grep -q 'libodbc'
			test -f "$ROOT/usr/lib/cmake/Qt6Sql/Qt6QODBCDriverPluginConfig.cmake"
		]],
		ibase = [[
			readelf -d "$ROOT/usr/lib/qt6/plugins/sqldrivers/libqsqlibase.so" | grep -q 'libfbclient'
			test -f "$ROOT/usr/lib/cmake/Qt6Sql/Qt6QIBaseDriverPluginConfig.cmake"
		]],
		["xcb-private-headers"] = [[
			test -f "$ROOT/usr/include/qt6xcb-private/qxcbintegration.h"
			test -f "$ROOT/usr/include/qt6xcb-private/gl_integrations/qxcbglintegration.h"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
