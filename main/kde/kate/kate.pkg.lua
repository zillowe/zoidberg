local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"84ae5dbb1083a2e075d8a2209039ccd9feeaf059ffe48d3fb68063cf3cb0d2ad1ee8bc42b71d8cf6285c918b047e507ec3b6ce79e152552b759753e55cca0f08"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC0-1.0",
	"GPL-2.0-or-later",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"MIT",
}

-- Kate and KWrite, KDE's text editors, as Arch Linux builds them (one
-- package since Arch Linux merged kwrite into kate): both applications, the
-- shared library, Kate's plugins (LSP client, git blame, build, project,
-- terminal, SQL with QtKeychain, ...) and the handbooks. The LSP servers,
-- git and Konsole are optional, as in Arch Linux; the ones packaged are
-- listed.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the ones
-- matching
-- kateapp-(session(_manager|s_action)|filetree_model|bytearraysplitter|diffwidget|location_history|kate_view_mgmt|kate_doc_manager|file_history)_test(|s)|kateapp-basic_ui_tests
-- are left out, as Alpine Linux leaves them out.

metadata({
	name = "kate",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Advanced text editor",
	website = "https://apps.kde.org/kate/",
	git = "https://invent.kde.org/utilities/kate",
	license = "CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "kate", "kwrite" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kate", "kwrite" },
		hints = { dnf = "kate", pacman = "kate" },
	},
	tags = { "kde", "editor", "text-editor", "lsp", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kate-"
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
					"zoi:@main/gpgmepp:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kbookmarks:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/knewstuff:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktexteditor:dev",
					"zoi:@main/kde/kuserfeedback:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/gpgmepp",
			"zoi:@main/kde/karchive",
			"zoi:@main/kde/kbookmarks",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kcompletion",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/knewstuff",
			"zoi:@main/kde/kparts",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/ktexteditor",
			"zoi:@main/kde/kuserfeedback",
			"zoi:@main/kde/kwidgetsaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/kxmlgui",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/syntax-highlighting",
		},
		optional = {
			"zoi:@core/git: the git blame and project plugins",
			"zoi:@core/llvm:clang: C and C++ LSP support (clangd)",
			"zoi:@main/kde/konsole: the terminal panel",
			"zoi:@main/kde/qt6-declarative: the RBQL plugin and QML LSP support",
			"zoi:@main/kde/qtkeychain-qt6: the SQL plugin",
			"zoi:@main/rust/rust-analyzer: Rust LSP support",
			-- Universal Ctags builds the index the CTags plugin reads.
			"zoi:@main/universal-ctags: the CTags plugin",
		},
	},
})

local src = "kate-" .. version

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
			ctest --test-dir build/kate --output-on-failure -j1 -E 'kateapp-(session(_manager|s_action)|filetree_model|bytearraysplitter|diffwidget|location_history|kate_view_mgmt|kate_doc_manager|file_history)_test(|s)|kateapp-basic_ui_tests'
	]])
	-- The staged files, and what the programs link.
	sh.run(
		[[
		test -e "$ROOT/usr/lib/libkateprivate.so.$VER"
		test -x "$ROOT/usr/bin/kate"
		test -x "$ROOT/usr/bin/kwrite"
		readelf -d "$ROOT/usr/bin/kate" | grep -q 'libkateprivate'
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/kio_kateexec.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/ktexteditor/bookmarksplugin.so"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/ktexteditor/cmaketoolsplugin.so"
		test -f "$ROOT/usr/share/applications/org.kde.kate.desktop"
		test -f "$ROOT/usr/share/applications/org.kde.kwrite.desktop"
	]],
		{ VER = version }
	)
	return true
end
