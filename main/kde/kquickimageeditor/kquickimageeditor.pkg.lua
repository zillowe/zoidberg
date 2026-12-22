local version = ZOI.VERSION or "0.7.0.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512sums), and the release is checked against its signature.
local sha512 =
	"9ff467c2cb46c4559d4aeed815bbbaa2407d89493d01679a23cfb9683e196fd9b2842241c306423ed272042e45c945b133197d51abdba158000ed5afd1b3d4e3"
-- The signers Arch Linux lists, as KDE's release keyring
-- (invent.kde.org/sysadmin/release-keyring) publishes them; keyservers
-- do not have Noah Davis's key. 0.7.0.1 is signed by Noah Davis.
local signing_keys = {
	"39FFA93CAE9C6AFC212AD00202325448204E452A", -- Carl Schwan
	"931703E04546328CEE35B5A51F7428FFC412A679", -- Noah Davis
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"CC0-1.0",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- KQuickImageEditor, KDE's image editing components for Qt Quick (crop,
-- resize, annotate; filters vectorized with Highway), as Arch Linux builds
-- it. Spectacle and Skanpage use it.
-- Alpine Linux does not run upstream's tests either, so test() checks the
-- staged files.
--   main: the library and QML module
--   dev:  the headers, .so link, CMake package and qmake module

metadata({
	name = "kquickimageeditor",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "QML image editing components",
	website = "https://invent.kde.org/libraries/kquickimageeditor",
	git = "https://invent.kde.org/libraries/kquickimageeditor",
	license = "BSD-2-Clause AND CC0-1.0 AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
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
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libKQuickImageEditor.so" },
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
			libs = { "libKQuickImageEditor.so.1" },
			hints = { dnf = "kquickimageeditor-qt6", pacman = "kquickimageeditor" },
		},
	},
	tags = { "kde", "qt6", "qml", "library", "image", "editor" },
	sources = {
		{
			url = "https://download.kde.org/stable/kquickimageeditor/kquickimageeditor-"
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
					"zoi:@core/highway:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-shadertools:dev",
					"zoi:@main/kde/qt6-tools:dev",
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
					"zoi:@core/highway",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kquickimageeditor",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
				},
			},
		},
	},
})

local src = "kquickimageeditor-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKQuickImageEditor.so",
	"usr/lib/qt6/mkspecs",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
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
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKQuickImageEditor.so.1"
			readelf -d "$ROOT/usr/lib/libKQuickImageEditor.so.1" | grep -q 'libQt6Quick'
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kquickimageeditor/qmldir"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKQuickImageEditor.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KQuickImageEditor/KQuickImageEditor/AnnotationDocument"
			test -f "$ROOT/usr/include/KQuickImageEditor/KQuickImageEditor/AnnotationTool"
			test -f "$ROOT/usr/lib/cmake/KQuickImageEditor/KQuickImageEditorConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKQuickImageEditor.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
