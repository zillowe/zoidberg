local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"65e9d84ddbe44b0e34374629156bcb48169bcc8e19857fbb140894b7f65b2bb6f6432770b4559915568b1f8fb267137a789ac4a72381ebcf2ce8e259aa202a16"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"CC0-1.0",
	"GPL-2.0-or-later",
	"LGPL-3.0-only",
	"MIT",
}

-- Ark, KDE's archive manager, as Arch Linux builds it: the application, its
-- KPart, the libarchive and libzip plugins, the command line tool plugins
-- (7z, rar, lrzip, ... run when installed) and the Dolphin context menu
-- actions. Arch Linux's optional tools are all packaged: 7-Zip, arj, lrzip,
-- lzop, unar from @main/unarchiver (free RAR extraction) and unrar (not
-- free software, in extra: an optional dependency only).
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the ones
-- matching kerfuffle-loadtest are left out, as Alpine Linux leaves them
-- out.

metadata({
	name = "ark",
	repo = "main/kde",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Archiving Tool",
	website = "https://apps.kde.org/ark/",
	git = "https://invent.kde.org/utilities/ark",
	license = "BSD-2-Clause AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-3.0-only AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "ark" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ark" },
		hints = { dnf = "ark", pacman = "ark" },
	},
	tags = { "kde", "archive", "compression", "zip", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/ark-"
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
					"zoi:@core/libarchive",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/kde/breeze-icons:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kpty:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/libzip:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libarchive",
			"zoi:@core/zlib",
			"zoi:@main/kde/breeze-icons",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kfilemetadata",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/kpty",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/libzip",
		},
		optional = {
			"zoi:@main/7zip: 7z support",
			"zoi:@extra/unrar: RAR extraction (the clirar plugin runs unrar)",
			"zoi:@main/arj: ARJ support",
			"zoi:@main/lrzip: LRZ support",
			"zoi:@main/lzop: LZO support",
			"zoi:@main/unarchiver: RAR extraction without unrar (the cliunarchiver plugin runs unar and lsar)",
		},
	},
})

local src = "ark-" .. version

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
			ctest --test-dir build --output-on-failure -E 'kerfuffle-loadtest'
	]])
	-- The staged files, and what the programs link.
	sh.run(
		[[
		test -e "$ROOT/usr/lib/libkerfuffle.so.26"
		test -x "$ROOT/usr/bin/ark"
		readelf -d "$ROOT/usr/lib/libkerfuffle.so.26" | grep -q 'libKF6KIOCore'
		test -f "$ROOT/usr/lib/qt6/plugins/kerfuffle/kerfuffle_cli7z.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kerfuffle/kerfuffle_cliarj.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kerfuffle/kerfuffle_clirar.so"
		test -f "$ROOT/usr/share/applications/org.kde.ark.desktop"
	]],
		{ VER = version }
	)
	return true
end
