local version = ZOI.VERSION or "6.0.0.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE GitLab's archive of the release tag, as Fedora downloads it; the
-- hash matches Fedora's sources file (SHA512). Arch Linux builds the same
-- tag from git. Upstream publishes no tarball or signature.
local sha512 =
	"f9212ccaac3139609e9576c747a60a03b1a865e09b20e047f64f520c4ae1b4d00543d08a908ff6b5da69a6e56f016f2e757fba0b7dba85647931bc037bd04d3f"
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"GPL-2.0-only",
	"GPL-3.0-or-later",
	"LicenseRef-Apache-2.0",
	"MIT",
}

-- KSeExpr, Krita's fork of Disney's SeExpr expression language (Krita's
-- SeExpr generator layer, @main/kde/krita), as Arch Linux builds it: Qt 6
-- with KI18n, the KSeExpr engine and the KSeExprUI editor widgets, the
-- parser from upstream's pregenerated sources, no LLVM backend. The
-- demos and tests are off, as Arch Linux; test() checks the staged files.
--   main: libKSeExpr, libKSeExprUI and translations
--   dev:  the headers, .so links, pkg-config file and CMake package

metadata({
	name = "kseexpr",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An embeddable expression evaluation engine (Krita fork)",
	website = "https://invent.kde.org/graphics/kseexpr",
	git = "https://invent.kde.org/graphics/kseexpr",
	license = "GPL-3.0-or-later AND Apache-2.0 AND BSD-3-Clause AND GPL-2.0-only AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Krita team and Walt Disney Animation Studios",
		website = "https://krita.org",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libKSeExpr.so", "libKSeExprUI.so" },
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
			libs = { "libKSeExpr.so.6" },
			hints = { dnf = "kseexpr", pacman = "kseexpr" },
		},
	},
	tags = { "kde", "qt6", "library", "expressions", "graphics" },
	sources = {
		{
			url = "https://invent.kde.org/graphics/kseexpr/-/archive/v"
				.. version
				.. "/kseexpr-v"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kseexpr",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kseexpr-v" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libKSeExpr.so",
	"usr/lib/libKSeExprUI.so",
	"usr/lib/cmake",
	"usr/share/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_DEMOS=OFF",
			"-DBUILD_TESTS=OFF",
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
			test -e "$ROOT/usr/lib/libKSeExpr.so.6"
			test -e "$ROOT/usr/lib/libKSeExprUI.so.6"
			readelf -d "$ROOT/usr/lib/libKSeExprUI.so.6" | grep -q 'libKF6I18n'
			test ! -e "$ROOT/usr/include"
		]],
		-- A program built with the staged headers evaluates an expression
		-- (with the build tree's library: the staged one is in main).
		dev = [[
			test -f "$ROOT/usr/include/KSeExpr/Expression.h"
			test -f "$ROOT/usr/lib/cmake/KSeExpr/kseexpr-config.cmake"
			cat > kseexpr-test.cpp <<'CPP'
#include <KSeExpr/Expression.h>
int main()
{
	KSeExpr::Expression e("1 + 2 * 3");
	if (!e.isValid())
		return 1;
	return e.evalFP()[0] == 7.0 ? 0 : 1;
}
CPP
			g++ -std=c++17 -I"$ROOT/usr/include" kseexpr-test.cpp -o kseexpr-test \
				-L"$PWD/build/src/KSeExpr" -lKSeExpr
			LD_LIBRARY_PATH="$PWD/build/src/KSeExpr" ./kseexpr-test
			test -L "$ROOT/usr/lib/libKSeExpr.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
