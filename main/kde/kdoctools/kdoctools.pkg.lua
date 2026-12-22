local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"045c880ece07a8dc2e53f948abbcd45c78b90e1d5917889c8533d3ddb387c2b2aacb194b8e2a6962a27a32fa7370dacb62492d98bd7ddbe293c273b69285d171"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it. Upstream's tests run in test() (Arch Linux does not
-- run them).
--   main: the library, tools and translations
--   dev:  headers, .so links and the CMake package

metadata({
	name = "kdoctools",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Documentation generation from docbook",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kdoctools",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only",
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
		main = { "checkXML6", "meinproc6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6DocTools.so",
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
			libs = { "libKF6DocTools.so.6" },
			hints = { dnf = "kf6-kdoctools", pacman = "kdoctools" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "docbook", "documentation" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kdoctools-"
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
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/perl/uri",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/ki18n:dev",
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
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kdoctools",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kdoctools-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
			"-DDocBookXSL_DIR=/usr/share/xml/docbook/xsl-stylesheets-nons",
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

	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-only.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-3.0-only.txt")
	zlicense(src .. "/LICENSES/LicenseRef-KDE-Accepted-LGPL.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, offscreen.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6DocTools.so.6"
			readelf -d "$ROOT/usr/lib/libKF6DocTools.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/checkXML6"
			test -x "$ROOT/usr/bin/meinproc6"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/meinproc6" --help >/dev/null
			ls "$ROOT"/usr/share/man/man1/meinproc6.1* >/dev/null
			test -d "$ROOT/usr/share/kf6/kdoctools/customization"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KDocTools/docbookxslt.h"
			test -f "$ROOT/usr/lib/cmake/KF6DocTools/KF6DocToolsConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6DocTools.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
