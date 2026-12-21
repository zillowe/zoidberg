local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"ec5106d61fd4db838858c240ec496a597f8276a0494fa656068ffcb5caa914be8105f5b8be4adda9b83d494912d4e22b43d6bb7bcaa8ebfca6cc29d0833a9ea2"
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
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
}

-- Skanpage, KDE's document scanner, as Arch Linux builds it: scanning
-- through @main/kde/ksanecore, editing through @main/kde/kquickimageeditor,
-- text recognition (OCR) through @main/tesseract and Leptonica, PDF export
-- and sharing (Purpose).
-- Upstream ships no tests that Alpine Linux runs, so test() checks the
-- staged files.

metadata({
	name = "skanpage",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utility to scan images and multi-page documents",
	website = "https://apps.kde.org/skanpage/",
	git = "https://invent.kde.org/utilities/skanpage",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-3.0-only AND LicenseRef-KDE-Accepted-GPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "skanpage" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "skanpage" },
		hints = { dnf = "skanpage", pacman = "skanpage" },
	},
	tags = { "kde", "scanner", "ocr", "documents", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/skanpage-"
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kquickimageeditor:dev",
					"zoi:@main/kde/ksanecore:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qt6-webengine:dev",
					"zoi:@main/leptonica:dev",
					"zoi:@main/tesseract:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kquickimageeditor",
			"zoi:@main/kde/ksanecore",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/purpose",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
			"zoi:@main/kde/qt6-webengine",
			"zoi:@main/leptonica",
			"zoi:@main/tesseract",
		},
	},
})

local src = "skanpage-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=OFF",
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
	-- The staged files, and what the programs link.
	sh.run(
		[[
		test -x "$ROOT/usr/bin/skanpage"
		readelf -d "$ROOT/usr/bin/skanpage" | grep -q 'libtesseract'
		test -f "$ROOT/usr/share/applications/org.kde.skanpage.desktop"
	]],
		{ VER = version }
	)
	return true
end
