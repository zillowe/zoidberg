local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash is upstream's published checksum file (the archive's .sha256
-- next to it on download.qt.io). The Qt Project signs no release archives.
local sha256 = "4b42a261247b0c6188216d026754c2c779f622a1e5cca5b863339e36c1332798"
local series = version:match("^(%d+%.%d+)")

-- Qt WebView: a QML WebView item using the platform's web engine, which on
-- Linux is Qt WebEngine (the webengine plugin). As Arch Linux builds it.
-- main has libQt6WebView*.so.6, the QML module and the plugin; dev the
-- headers, .so links, CMake packages, pkg-config files, mkspecs, metatypes
-- and module descriptions.
-- Not run: upstream's tests (they need a display). test() checks the
-- plugin and QML module are installed and the plugin's links resolve.

metadata({
	name = "webview",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Provides a way to display web content in a QML application",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtwebview.git",
	license = "LGPL-3.0-only OR GPL-3.0-only WITH Qt-GPL-exception-1.0 OR LicenseRef-Qt-Commercial",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company",
		website = "https://www.qt.io",
	},
	-- main: libQt6WebView.so.6, libQt6WebViewQuick.so.6, the QtWebView QML
	--   module and the webengine webview plugin
	-- dev: headers, .so links, CMake packages, pkg-config files, mkspecs,
	--   metatypes and module descriptions
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libQt6WebView.so", "libQt6WebViewQuick.so" },
		dev = {},
	},
	replaces = { "@main/kde/qt6-webview<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6WebView.so.6" },
			hints = { dnf = "qt6-qtwebview", pacman = "qt6-webview", apt = "libqt6webview6" },
		},
	},
	tags = { "qt", "qt6", "web", "qml", "library" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. series
				.. "/"
				.. version
				.. "/submodules/qtwebview-everywhere-src-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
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
					"zoi:@core/ninja",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/webengine:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6/webengine",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/webview",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
				},
			},
		},
	},
})

local src = "qtwebview-everywhere-src-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libQt6*.so",
	"usr/lib/libQt6*.prl",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/qt6/mkspecs",
	"usr/lib/qt6/metatypes",
	"usr/lib/qt6/modules",
}

function build()
	once.run("built", function()
		sh.run([[
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_MESSAGE_LOG_LEVEL=STATUS \
				-DCMAKE_TOOLCHAIN_FILE=/usr/lib/cmake/Qt6/qt.toolchain.cmake
		]], { SRC = src })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	for _, l in ipairs({ "GPL-3.0-only", "LGPL-3.0-only", "LicenseRef-Qt-Commercial", "Qt-GPL-exception-1.0" }) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			lib="$ROOT/usr/lib"
			ls "$lib"/libQt6WebView.so.6* "$lib"/libQt6WebViewQuick.so.6* >/dev/null
			test -f "$lib/qt6/qml/QtWebView/qmldir"
			plugin="$lib/qt6/plugins/webview/libqtwebview_webengine.so"
			test -f "$plugin"
			# The plugin loads Qt WebEngine Quick, and every library resolves.
			readelf -d "$plugin" | grep -q 'libQt6WebEngineQuick\.so'
			! LD_LIBRARY_PATH="$lib" ldd "$plugin" | grep -q 'not found'
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtWebView/QtWebView"
			test -f "$ROOT/usr/lib/cmake/Qt6WebView/Qt6WebViewConfig.cmake"
			test -L "$ROOT/usr/lib/libQt6WebView.so"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" Qt6WebView
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
