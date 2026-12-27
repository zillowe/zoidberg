local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"f81b13a1bb8e697c8f233ddce31310e75eccfbfe77bb87e67852c502ec3faec62e7562f2b8a63dd19d098e72f97f018afdd146e0f94e57a509560c0f8f74c997"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"CC0-1.0",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"MIT",
}

-- KTextEditor, the editor component of Kate and KDevelop (katepart), as
-- Arch Linux builds it: KAuth integration for saving files as root,
-- EditorConfig support, text to speech and the script tester.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the encoding
-- conversion tests are left out, as Alpine Linux leaves them out.
--   main: the libraries, programs, plugins and data
--   dev:  the headers, .so links, CMake package and KDevelop templates

metadata({
	name = "ktexteditor",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Advanced embeddable text editor",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/ktexteditor",
	license = "BSD-2-Clause AND CC0-1.0 AND LGPL-2.0-only AND LGPL-2.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ktexteditor-script-tester6" },
		dev = {},
	},
	sub_provides = {
		main = { "libKF6TextEditor.so" },
		dev = {},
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
			libs = { "libKF6TextEditor.so.6" },
			hints = { dnf = "kf6-ktexteditor", pacman = "ktexteditor" },
		},
	},
	tags = { "kde", "kf6", "frameworks", "qt", "library", "editor", "text" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/ktexteditor-"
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
					"zoi:@core/python",
					"zoi:@main/editorconfig-core-c:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6-speech:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/editorconfig-core-c",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kauth",
					"zoi:@main/kde/kcodecs",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kcompletion",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kitemviews",
					"zoi:@main/kde/kparts",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6-speech",
					"zoi:@main/kde/sonnet",
					"zoi:@main/kde/syntax-highlighting",
				},
				optional = {
					"zoi:@core/git: git integration",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kauth:dev",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kcompletion:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kparts:dev",
					"zoi:@main/kde/ktexteditor",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6-speech:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
				},
			},
		},
	},
})

local src = "ktexteditor-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
	"usr/share/kdevappwizard",
}

function build()
	once.run("built", function()
		-- testAboutToSave opens and saves its own source, by __FILE__, which
		-- the build's prefix map turns into a path that does not exist.
		sh.run(
			[[
			cd "$SRC/autotests/src"
			sed -i 's|QString::fromUtf8(__FILE__)|QStringLiteral(TEST_DATA_DIR "../src/katedocument_test.cpp")|' katedocument_test.cpp
			grep -q 'TEST_DATA_DIR "../src/katedocument_test.cpp"' katedocument_test.cpp
		]],
			{ SRC = src }
		)
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib/kf6, not /usr/libexec/kf6.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=ON",
		})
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

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests, on Qt's offscreen platform with a private home
		-- and runtime directory.
		local skip = "(encoding_utf8.txt_diff|encoding_cp1251.txt_diff|encoding_cyrillic_utf8.txt_diff|encoding_koi8-r.txt_diff|encoding_latin15-with-utf8-bom.txt_diff|encoding_latin15.txt_diff|encoding_one-char-latin-15.txt_diff|encoding_utf16.txt_diff|encoding_utf16be.txt_diff|encoding_utf32.txt_diff|encoding_utf32be.txt_diff|encoding_utf8-bom-only.txt_diff)"
		sh.run(
			[[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				ctest --test-dir build --output-on-failure ${SKIP:+-E "$SKIP"}
		]],
			{ SKIP = skip }
		)
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6TextEditor.so.6"
			readelf -d "$ROOT/usr/lib/libKF6TextEditor.so.6" | grep -q 'libeditorconfig'
			test -x "$ROOT/usr/bin/ktexteditor-script-tester6"
			test -x "$ROOT/usr/lib/kf6/kauth/kauth_ktexteditor_helper"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/parts/katepart.so"
			test ! -e "$ROOT/usr/lib/libKF6TextEditor.so"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KF6/KTextEditor"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6TextEditor/KF6TextEditorConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6TextEditor.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
