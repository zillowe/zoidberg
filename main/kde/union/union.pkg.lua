local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512; Fedora does not package Union), and the release is checked
-- against its signature, made with a key Arch Linux lists.
local sha512 =
	"6d496f06fff108a2e935c4329c3e94bb58528ab628fd2866283117abcf792798eac61cc0c5b1159602a8246a836821d356f7deb813e47144383d7304332ea5ec"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key, bound with SHA-1 self-signatures, and Marco
-- Martin's DSA-1024 key, which Zoi rejects; the releases are signed by
-- the keys below.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
	"MIT",
}

-- Union, Plasma's CSS-driven style engine for both Qt Quick and Qt Widgets
-- (parsed with @main/kde/cxx-rust-cssparser), with its QtWidgets output
-- (-DBUILD_OUTPUT_QTWIDGETS=ON) and tools, as Arch Linux builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the libraries, plugins, QML modules, tools and data
--   dev:  the headers, .so link and CMake package

metadata({
	name = "union",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A Qt style supporting both QtQuick and QtWidgets",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/union",
	license = "BSD-2-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL AND MIT",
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
		main = { "union-ruleinspector", "union-styletool" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libUnion.so",
			"libUnionQuickImpl.so",
			"libUnionQuickStyle.so",
		},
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
			libs = { "libUnion.so.6" },
			hints = { dnf = "union", pacman = "union" },
		},
	},
	tags = { "kde", "plasma", "qt", "style", "theme" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/union-"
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
					"zoi:@core/zlib",
					"zoi:@main/kde/cxx-rust-cssparser:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/kiconthemes:dev",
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
					"zoi:@core/zlib",
					"zoi:@main/kde/cxx-rust-cssparser",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/union",
				},
			},
		},
	},
})

local src = "union-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libUnion.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_OUTPUT_QTWIDGETS=ON",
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
			test -e "$ROOT/usr/lib/libUnion.so.6"
			test -e "$ROOT/usr/lib/libUnionQuickImpl.so.6"
			test -e "$ROOT/usr/lib/libUnionQuickStyle.so.6"
			test -x "$ROOT/usr/bin/union-ruleinspector"
			test -x "$ROOT/usr/bin/union-styletool"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kirigami/platform/org.kde.union.so"
			test -f "$ROOT/usr/lib/qt6/plugins/styles/UnionWidgetsStyle.so"
			test -f "$ROOT/usr/lib/qt6/plugins/union/union-colorprovider-kcolorscheme.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/union/impl/qmldir"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/union/qmldir"
			test ! -e "$ROOT/usr/lib/libUnion.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/union"
			grep -q "$VER" "$ROOT/usr/lib/cmake/Union/UnionConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libUnion.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
