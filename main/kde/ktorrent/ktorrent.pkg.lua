local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"d959f87f4bc720f2c0da7e14c0d2455dcc56898eb203925a5413a2641d5d47a13ad7493deb1e644b05174f65912aae5902c1bceec40d81a8449ed9faf6386205"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"Qt-Commercial-exception-1.0",
}

-- KTorrent, KDE's BitTorrent client (on @main/kde/libktorrent), as Arch
-- Linux builds it, with every plugin: bandwidth scheduler, download order,
-- IP filter, info widget (GeoIP through libmaxminddb), log viewer, magnet
-- generator, media player (Qt Multimedia, TagLib), scan folder, scan for
-- lost files, search (Qt WebEngine), shutdown, statistics (KPlotting),
-- syndication (RSS), UPnP and zeroconf (KDNSSD), and the handbook.
-- Arch Linux lists the plugins' libraries as optional; built here, they
-- are linked, so they are required. Upstream's tests run in test() on
-- Qt's offscreen platform.

metadata({
	name = "ktorrent",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A powerful BitTorrent client for KDE",
	website = "https://apps.kde.org/ktorrent/",
	git = "https://invent.kde.org/network/ktorrent",
	license = "GPL-2.0-or-later AND GPL-2.0-only AND GPL-3.0-only AND LGPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "ktorrent", "ktmagnetdownloader", "ktupnptest" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ktorrent" },
		hints = { dnf = "ktorrent", pacman = "ktorrent" },
	},
	tags = { "kde", "bittorrent", "p2p", "network", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/ktorrent-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libmaxminddb",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/boost:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdnssd:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/knotifyconfig:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kplotting:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/libktorrent:dev",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/kde/syndication:dev",
					"zoi:@main/taglib:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libmaxminddb",
			"zoi:@main/kde/karchive",
			"zoi:@main/kde/kcmutils",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdnssd",
			"zoi:@main/kde/kglobalaccel",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kitemviews",
			"zoi:@main/kde/knotifications",
			"zoi:@main/kde/knotifyconfig",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/kplotting",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/libktorrent",
			"zoi:@main/kde/qt6-5compat",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-multimedia",
			"zoi:@main/kde/qt6-webengine",
			"zoi:@main/kde/syndication",
			"zoi:@main/taglib",
		},
	},
})

local src = "ktorrent-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=ON",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	-- libktcore is private to KTorrent and its plugins; upstream installs
	-- no headers for it, so its unversioned link is not needed.
	sh.run([[rm -f "$ROOT/usr/lib/libktcore.so"]])
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	-- Upstream's tests, on Qt's offscreen platform with a private home
	-- and runtime directory.
	sh.run([[
		rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
		HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
			ctest --test-dir build --output-on-failure
	]])
	-- The staged program, its plugins (each one built) and data.
	sh.run([[
		test -x "$ROOT/usr/bin/ktorrent"
		readelf -d "$ROOT/usr/bin/ktorrent" | grep -q 'libKTorrent6'
		p="$ROOT/usr/lib/qt6/plugins/ktorrent_plugins"
		for plugin in BandwidthScheduler DownloadOrder IPFilter InfoWidget LogViewer \
			MagnetGenerator MediaPlayer ScanFolder ScanForLostFiles Search Shutdown \
			Stats Syndication UPnP Zeroconf; do
			test -f "$p/${plugin}Plugin.so"
		done
		readelf -d "$p/InfoWidgetPlugin.so" | grep -q 'libmaxminddb'
		readelf -d "$p/SearchPlugin.so" | grep -q 'libQt6WebEngine'
		test -f "$ROOT/usr/share/applications/org.kde.ktorrent.desktop"
		test -f "$ROOT/usr/share/metainfo/org.kde.ktorrent.appdata.xml"
	]])
	return true
end
