local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"d1f930b030995cdd25b9877115b1ee7c77c617be2e1d7345b99cc33e68b80c462283fb0e5458cf627fc0fe7505577fef36f7284e3210c9046e061a87642b81c2"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it. Upstream's tests run in test() (Arch Linux does not
-- run them).
--   main: the library, QML modules, tools and translations
--   dev:  headers, .so links and the CMake package

metadata({
	name = "syntax-highlighting",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Syntax highlighting engine for structured text and code",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/syntax-highlighting",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-3.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND MIT",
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
		main = { "ksyntaxhighlighter6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6SyntaxHighlighting.so",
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
			libs = { "libKF6SyntaxHighlighting.so.6" },
			hints = { dnf = "kf6-syntax-highlighting", pacman = "syntax-highlighting" },
		},
	},
	tags = { "kde", "frameworks", "qt6", "syntax-highlighting", "editor" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/syntax-highlighting-"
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
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@main/kde/qt6-declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/syntax-highlighting",
				},
			},
		},
	},
})

local src = "syntax-highlighting-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
			"-DQRC_SYNTAX=OFF",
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

	zlicense(src .. "/LICENSES/BSD-2-Clause.txt")
	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-only.txt")
	zlicense(src .. "/LICENSES/GPL-3.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/MIT.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them, without the two
			# highlighter output tests.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			echo "DIAG jit off"; QT_ENABLE_REGEXP_JIT=0 build/bin/folding_test 2>&1 | grep -E '^(FAIL|Totals)' || true
			echo "DIAG log"; QT_FORCE_STDERR_LOGGING=1 QT_LOGGING_RULES="*.debug=true" build/bin/folding_test 2>&1 | grep -vE '^(PASS|[-+ @])' | cut -c1-300 | sort | uniq -c | sort -rn | head -60 || true
			printf '```js\nfoo\n```\n\n<table>\n</table>\n' > t.md; build/bin/ksyntaxhighlighter6 -f ansi -S all -s Markdown t.md 2>&1 | cut -c1-300 | head -60 || true
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E '(test|html)highlighter_test'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6SyntaxHighlighting.so.6"
			readelf -d "$ROOT/usr/lib/libKF6SyntaxHighlighting.so.6" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/ksyntaxhighlighter6"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/syntaxhighlighting/qmldir"
			test -f "$ROOT/usr/share/org.kde.syntax-highlighting/syntax-bundled/cpp.xml"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/KSyntaxHighlighting/KSyntaxHighlighting/abstracthighlighter.h"
			test -f "$ROOT/usr/lib/cmake/KF6SyntaxHighlighting/KF6SyntaxHighlightingConfig.cmake"
			test -L "$ROOT/usr/lib/libKF6SyntaxHighlighting.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
