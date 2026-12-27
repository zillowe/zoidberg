local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"b19cd42204e1eb53575719260b1b5043262682e814ac7ab04275b8f027616ed7c4669ad2460d47d20225a6d1885df6d077fd15b11d8c739b86d566cd4d024b1d"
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
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- KXmlGui: XML-described, user configurable main windows, menus and
-- toolbars, with global shortcuts (KGlobalAccel) and the Qt Designer
-- plugin, and the Python bindings (PySide6), as Arch Linux builds it.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them); the XML GUI,
-- toolbar, tooltip helper and main window unit tests, which are broken,
-- are left out (as Alpine Linux).
--   main: the libraries, plugins, data and the Python module
--   dev:  the headers, .so links and CMake package

metadata({
	name = "kxmlgui",
	repo = "main/kde",
	version = version,
	revision = "3",
	build_flags = { platforms = { linux = {
		cflags = { append = "-flto=auto -ffat-lto-objects" },
		ldflags = { append = "-flto=auto" },
	} } },
	debug = { sub_package = true },
	description = "User configurable main windows",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kxmlgui",
	license = "BSD-2-Clause AND CC0-1.0 AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "libKF6XmlGui.so" },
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
			libs = { "libKF6XmlGui.so.6" },
			hints = { dnf = "kf6-kxmlgui", pacman = "kxmlgui" },
		},
	},
	tags = { "kde", "kf6", "frameworks", "qt", "library", "widgets", "ui" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kxmlgui-"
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
					-- The Python bindings.
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/setuptools",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/pyside6:dev",
					"zoi:@main/kde/qt6-base:dev",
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
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kconfigwidgets",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kglobalaccel",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kitemviews",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/pyside6: Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kxmlgui-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
}

function build()
	once.run("built", function()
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
		local skip = "(kxmlgui|ktoolbar|ktooltiphelper|kmainwindow)_unittest"
		sh.run(
			[[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			LC_ALL=C.UTF-8 HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				ctest --test-dir build --output-on-failure ${SKIP:+-E "$SKIP"}
		]],
			{ SKIP = skip }
		)
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6XmlGui.so.6"
			readelf -d "$ROOT/usr/lib/libKF6XmlGui.so.6" | grep -q 'libKF6GlobalAccel'
			test -f "$ROOT/usr/lib/qt6/plugins/designer/kxmlgui6widgets.so"
			grep -q -- '-flto=auto -ffat-lto-objects' build/build.ninja
			# The Python module loads and works.
			py="$(ls "$ROOT"/usr/lib/python3*/site-packages/KXmlGui.*.so)"
			readelf -d "$py" | grep -q 'libKF6XmlGui\.so\.6'
			readelf -d "$py" | grep -q 'libpyside6\.abi3\.so'
			PYTHONPATH="${py%/*}" LD_LIBRARY_PATH="$ROOT/usr/lib" QT_QPA_PLATFORM=offscreen python -c '
from PySide6.QtGui import QAction
from PySide6.QtWidgets import QApplication
from KXmlGui import KActionCollection
app = QApplication([])
actions = KActionCollection(app, "zoi")
actions.addAction("quit", QAction("Quit", app))
assert actions.count() == 1, actions.count()
'
			test ! -e "$ROOT/usr/lib/libKF6XmlGui.so"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KF6/KXmlGui"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6XmlGui/KF6XmlGuiConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6XmlGui.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
