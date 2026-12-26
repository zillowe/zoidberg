local version = ZOI.VERSION or "5.15.18"
local once = REQUIRE("once")
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- Qt's last open-source 5.15 release tarball; the hash matches Fedora's
-- sources file (SHA512). Qt does not sign its tarballs.
local sha512 =
	"d39c831e6f3ddcd6a50f103ff60a0700b451f137782249508b7447a80066e3e9259c9b5038e6077ccf8df06b6afefec232c3c4dd331d85765089c92571708206"
-- KDE's Qt 5 patch collection (the kde/5.15 branch since v5.15.18-lts-lgpl)
-- as one patch, from Fedora's lookaside cache; the hash is Fedora's sources
-- file's. Arch Linux builds the same branch from a git commit instead,
-- which has no published tarball hash.
local rollup = "kde-5.15-rollup-20251104.patch.gz"
local rollup_sha512 =
	"f45350403574b41002452a0597dd2f463a900f95d50192e71676a1fe145ed791af42e7f356502fe82011902731a6bb80c5386f836dd2a12d2e59e1cf7482468f"

-- Qt 5 for the applications that still need it, as Arch Linux builds
-- qt5-base: Arch's layout (headers in /usr/include/qt, mkspecs and plugins
-- under /usr/lib/qt, the tools in /usr/bin with -qt5 links), linked
-- OpenSSL, D-Bus and journald, the system SQLite, HarfBuzz,
-- double-conversion, md4c, libproxy, libinput, tslib, xkbcommon and CUPS,
-- the GTK 3 platform theme and the MariaDB, PostgreSQL, ODBC, TDS
-- (FreeTDS, for Sybase and MS SQL Server) and SQLite SQL drivers, with LTO
-- (and fat static helper libraries). The patches: KDE's patch collection
-- and Fedora's GCC 11 and qtsan header fixes (the tarball plus these is
-- what Fedora builds), and Arch Linux's qmake ones (qmake uses the build
-- flags of the environment, does not strip, and links with LTO).
--
-- Differences: Qt 5.15 does not build against OpenSSL 4 without Arch
-- Linux's and Fedora's porting patches (written for their own trees), so
-- it links the OpenSSL 3.5 LTS libraries (@core/openssl-3) instead; the
-- TDS driver's FreeTDS links OpenSSL 4 (libssl.so.4), so an application
-- using that driver loads both. The Firebird/InterBase driver is built too
-- (Arch Linux leaves it off, though its optional dependencies name
-- libfbclient), linked with -lfbclient: Qt 5's configure test looks for
-- Firebird's old libgds.
--
-- Split as @main/kde/qt6/base:
--   main:  the libraries, plugins and tools
--   dev:   headers, .so links, CMake packages, pkg-config files, mkspecs
--          and the static helper modules
--   gtk3:  the GTK 3 platform theme
--   mysql, psql, odbc, tds, ibase: the MariaDB/MySQL, PostgreSQL, ODBC,
--          TDS and Firebird/InterBase SQL drivers
-- Each plugin sub-package carries its plugin's CMake file.

metadata({
	name = "base",
	repo = "main/kde/qt5",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A cross-platform application and UI framework (Qt 5)",
	website = "https://www.qt.io",
	git = "https://invent.kde.org/qt/qt/qtbase",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company, the Qt Project and the KDE Community",
		website = "https://www.qt.io",
	},
	sub_packages = { "main", "dev", "gtk3", "mysql", "psql", "odbc", "tds", "ibase" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"moc",
			"moc-qt5",
			"qmake",
			"qmake-qt5",
			"rcc",
			"rcc-qt5",
			"uic",
			"uic-qt5",
			"qdbuscpp2xml",
			"qdbuscpp2xml-qt5",
			"qdbusxml2cpp",
			"qdbusxml2cpp-qt5",
			"qlalr",
			"qlalr-qt5",
			"qvkgen",
			"qvkgen-qt5",
			"tracegen",
			"tracegen-qt5",
			"syncqt.pl",
			"syncqt.pl-qt5",
			"fixqt4headers.pl",
			"fixqt4headers.pl-qt5",
		},
		dev = {},
		gtk3 = {},
		mysql = {},
		psql = {},
		odbc = {},
		tds = {},
		ibase = {},
	},
	sub_provides = {
		main = {
			"libQt5Concurrent.so",
			"libQt5Core.so",
			"libQt5DBus.so",
			"libQt5EglFSDeviceIntegration.so",
			"libQt5EglFsKmsSupport.so",
			"libQt5Gui.so",
			"libQt5Network.so",
			"libQt5OpenGL.so",
			"libQt5PrintSupport.so",
			"libQt5Sql.so",
			"libQt5Test.so",
			"libQt5Widgets.so",
			"libQt5XcbQpa.so",
			"libQt5Xml.so",
		},
		dev = {},
		gtk3 = {},
		mysql = {},
		psql = {},
		odbc = {},
		tds = {},
		ibase = {},
	},
	replaces = { "@main/kde/qt5-base<=5.15.18" },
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
			libs = { "libQt5Core.so.5", "libQt5Gui.so.5", "libQt5Widgets.so.5" },
			hints = { dnf = "qt5-qtbase", pacman = "qt5-base", apt = "libqt5core5t64" },
		},
	},
	tags = { "qt", "qt5", "c++", "library", "gui", "framework" },
	sources = {
		{
			url = "https://download.qt.io/archive/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtbase-everywhere-opensource-src-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
		{
			url = "https://src.fedoraproject.org/repo/pkgs/rpms/qt5-qtbase/"
				.. rollup
				.. "/sha512/"
				.. rollup_sha512
				.. "/"
				.. rollup,
			sha512 = rollup_sha512,
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/harfbuzz",
					"zoi:@core/icu",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/make",
					"zoi:@core/mariadb-connector-c",
					"zoi:@core/openssl-3",
					"zoi:@core/patch",
					"zoi:@core/pcre2",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/postgresql:libs",
					"zoi:@core/python",
					"zoi:@core/sqlite",
					"zoi:@core/systemd:libs",
					"zoi:@core/unixodbc",
					"zoi:@core/vulkan-headers",
					"zoi:@core/xorg/libice:dev",
					"zoi:@core/xorg/libsm:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/xorg/xcb-util:dev",
					"zoi:@core/xorg/xcb-util-image:dev",
					"zoi:@core/xorg/xcb-util-keysyms:dev",
					"zoi:@core/xorg/xcb-util-renderutil:dev",
					"zoi:@core/xorg/xcb-util-wm:dev",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/cups:dev",
					"zoi:@main/double-conversion:dev",
					"zoi:@main/freetds:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/libfbclient:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/libinput",
					"zoi:@main/libproxy:dev",
					"zoi:@main/md4c:dev",
					"zoi:@main/mesa",
					"zoi:@main/mtdev",
					"zoi:@main/tslib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/icu",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxkbcommon:x11",
					"zoi:@core/openssl-3",
					"zoi:@core/pcre2",
					"zoi:@core/sqlite",
					"zoi:@core/systemd:libs",
					"zoi:@core/xorg/libice",
					"zoi:@core/xorg/libsm",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxrender",
					"zoi:@core/xorg/xcb-util-image",
					"zoi:@core/xorg/xcb-util-keysyms",
					"zoi:@core/xorg/xcb-util-renderutil",
					"zoi:@core/xorg/xcb-util-wm",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/cups:libs",
					"zoi:@main/double-conversion",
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
					"zoi:@main/kde/qt5/translations: translations of Qt's own strings",
					"zoi:@main/kde/qt5/svg: to use SVG icon themes",
					"zoi:@main/kde/qt5/wayland: to run Qt 5 applications in a Wayland session",
					"zoi:@main/kde/qt5/base:gtk3: GTK 3 platform theme",
					"zoi:@main/kde/qt5/base:mysql: MariaDB/MySQL SQL driver",
					"zoi:@main/kde/qt5/base:psql: PostgreSQL SQL driver",
					"zoi:@main/kde/qt5/base:odbc: ODBC SQL driver",
					"zoi:@main/kde/qt5/base:tds: TDS (Sybase, MS SQL Server) SQL driver",
					"zoi:@main/kde/qt5/base:ibase: Firebird/InterBase SQL driver",
					"zoi:@core/perl: for fixqt4headers and syncqt",
				},
			},
			dev = {
				required = {
					"zoi:@core/vulkan-headers",
					"zoi:@main/kde/qt5/base",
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
					"zoi:@main/kde/qt5/base",
					"zoi:@main/pango",
				},
			},
			mysql = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/mariadb-connector-c",
					"zoi:@main/kde/qt5/base",
				},
			},
			psql = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/postgresql:libs",
					"zoi:@main/kde/qt5/base",
				},
			},
			odbc = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/unixodbc",
					"zoi:@main/kde/qt5/base",
				},
			},
			tds = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/freetds",
					"zoi:@main/kde/qt5/base",
				},
			},
			ibase = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt5/base",
					"zoi:@main/libfbclient",
				},
			},
		},
	},
})

local src = "qtbase-everywhere-src-" .. version
local dev_files = {
	"usr/include/qt",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/qt/mkspecs",
	"usr/lib/libQt5*.so",
	"usr/lib/libQt5*.prl",
	"usr/lib/libQt5*.a",
}
-- Each plugin sub-package: the plugin and its CMake file.
local plugin_files = {
	gtk3 = {
		"usr/lib/qt/plugins/platformthemes/libqgtk3.so",
		"usr/lib/cmake/Qt5Gui/Qt5Gui_QGtk3ThemePlugin.cmake",
	},
	mysql = {
		"usr/lib/qt/plugins/sqldrivers/libqsqlmysql.so",
		"usr/lib/cmake/Qt5Sql/Qt5Sql_QMYSQLDriverPlugin.cmake",
	},
	psql = {
		"usr/lib/qt/plugins/sqldrivers/libqsqlpsql.so",
		"usr/lib/cmake/Qt5Sql/Qt5Sql_QPSQLDriverPlugin.cmake",
	},
	odbc = {
		"usr/lib/qt/plugins/sqldrivers/libqsqlodbc.so",
		"usr/lib/cmake/Qt5Sql/Qt5Sql_QODBCDriverPlugin.cmake",
	},
	tds = {
		"usr/lib/qt/plugins/sqldrivers/libqsqltds.so",
		"usr/lib/cmake/Qt5Sql/Qt5Sql_QTDSDriverPlugin.cmake",
	},
	ibase = {
		"usr/lib/qt/plugins/sqldrivers/libqsqlibase.so",
		"usr/lib/cmake/Qt5Sql/Qt5Sql_QIBaseDriverPlugin.cmake",
	},
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			p="$PKGLUADIR/patches"
			patch -Np1 -i "$p/0001-qt5-qtbase-gcc11.patch"
			zcat "../$ROLLUP" | patch -Np1
			patch -Np1 -i "$p/0002-fix-missing-qtsan-include.patch"
			patch -Np1 -i "$p/0003-qmake-system-cflags.patch"
			patch -Np1 -i "$p/0004-qmake-nostrip-ltcg.patch"
		]],
			{ SRC = src, ROLLUP = rollup }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure -confirm-license -opensource -v \
				-prefix /usr \
				-docdir /usr/share/doc/qt \
				-headerdir /usr/include/qt \
				-archdatadir /usr/lib/qt \
				-datadir /usr/share/qt \
				-sysconfdir /etc/xdg \
				-examplesdir /usr/share/doc/qt/examples \
				-plugin-sql-psql -plugin-sql-mysql -plugin-sql-sqlite -plugin-sql-odbc \
				-plugin-sql-tds -plugin-sql-ibase \
				IBASE_LIBS=-lfbclient \
				-system-sqlite \
				-openssl-linked \
				OPENSSL_INCDIR=/usr/include/openssl-3 \
				OPENSSL_LIBDIR=/usr/lib/openssl-3 \
				OPENSSL_LIBS="-L/usr/lib/openssl-3 -lssl -lcrypto" \
				-gtk \
				-nomake examples \
				-no-rpath \
				-dbus-linked \
				-system-harfbuzz \
				-journald \
				-libproxy \
				-no-mimetype-database \
				-no-use-gold-linker \
				-no-reduce-relocations \
				-no-strip \
				-ltcg
			# No configure flag for fat static libraries with LTO (as Arch Linux).
			bin/qmake CONFIG+=fat-static-lto -- -redo
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		make -C "$SRC" INSTALL_ROOT="$ROOT" install
		# The .prl files name the build directory (as Arch Linux, drop it).
		find "$ROOT/usr/lib" -type f -name '*.prl' -exec sed -i -e '/^QMAKE_PRL_BUILD_DIR/d' {} \;
		sed -i "s|$PWD/$SRC|/usr|" "$ROOT/usr/lib/qt/mkspecs/modules/qt_lib_bootstrap_private.pri"
		# The tools also as <tool>-qt5, as Arch Linux.
		for b in "$ROOT"/usr/bin/*; do
			ln -s "$(basename "$b")" "$b-qt5"
		done
	]],
		{ SRC = src }
	)
	if sub == "main" then
		for _, paths in pairs(plugin_files) do
			files.remove(paths)
		end
		files.remove(dev_files)
	elseif sub == "dev" then
		for _, paths in pairs(plugin_files) do
			files.remove(paths)
		end
		files.keep(dev_files)
	else
		files.keep(plugin_files[sub])
	end
	local dir = sub == "main" and "qt5-base" or ("qt5-base-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSE* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged tools report the version and Arch Linux's layout; the
		-- libraries link OpenSSL 3 and the system libraries.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib" QT_QPA_PLATFORM=offscreen
			"$ROOT/usr/bin/qmake" -query QT_VERSION | grep -qx "$VER"
			"$ROOT/usr/bin/qmake" -query QT_INSTALL_HEADERS | grep -q '/usr/include/qt$'
			"$ROOT/usr/bin/moc" -v | grep -q "$VER"
			test -L "$ROOT/usr/bin/moc-qt5"
			readelf -d "$ROOT/usr/lib/libQt5Network.so.5" | grep -q 'libssl\.so\.3'
			readelf -d "$ROOT/usr/lib/libQt5Core.so.5" | grep -q 'libdouble-conversion'
			p="$ROOT/usr/lib/qt/plugins"
			for f in platforms/libqxcb.so sqldrivers/libqsqlite.so platformthemes/libqxdgdesktopportal.so; do
				test -f "$p/$f"
			done
			test ! -e "$p/platformthemes/libqgtk3.so"
			test ! -e "$p/sqldrivers/libqsqltds.so"
			test ! -e "$p/sqldrivers/libqsqlibase.so"
			test ! -e "$ROOT/usr/include/qt"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt/QtCore/QObject"
			test -f "$ROOT/usr/lib/cmake/Qt5Core/Qt5CoreConfig.cmake"
			test -f "$ROOT/usr/lib/qt/mkspecs/linux-g++/qmake.conf"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt5Core)" = "$VER"
			! grep -rq QMAKE_PRL_BUILD_DIR "$ROOT"/usr/lib/libQt5Core.prl
		]],
		gtk3 = [[readelf -d "$ROOT/usr/lib/qt/plugins/platformthemes/libqgtk3.so" | grep -q 'libgtk-3']],
		mysql = [[readelf -d "$ROOT/usr/lib/qt/plugins/sqldrivers/libqsqlmysql.so" | grep -q 'libmariadb']],
		psql = [[readelf -d "$ROOT/usr/lib/qt/plugins/sqldrivers/libqsqlpsql.so" | grep -q 'libpq']],
		odbc = [[readelf -d "$ROOT/usr/lib/qt/plugins/sqldrivers/libqsqlodbc.so" | grep -q 'libodbc']],
		tds = [[
			readelf -d "$ROOT/usr/lib/qt/plugins/sqldrivers/libqsqltds.so" | grep -q 'libsybdb'
			test -f "$ROOT/usr/lib/cmake/Qt5Sql/Qt5Sql_QTDSDriverPlugin.cmake"
		]],
		ibase = [[
			readelf -d "$ROOT/usr/lib/qt/plugins/sqldrivers/libqsqlibase.so" | grep -q 'libfbclient'
			test -f "$ROOT/usr/lib/cmake/Qt5Sql/Qt5Sql_QIBaseDriverPlugin.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
