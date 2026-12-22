local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"9148f45572d624539d5d5504a85023de88fbc54d10ce42838b19c2c59b7b79f148e0a5f5bee36caba52c8476bf7f8c9370b5ce87ab855646dbaa29bfe3cdd2b2"
-- KDE Frameworks' release managers (listed by Arch Linux). David Faure's
-- key is keys.openpgp.org's copy; keys.openpgp.org does not serve Nicolas
-- Fella's, who signed 6.33.0, so that one is keyserver.ubuntu.com's copy
-- (an Ed25519 key, bound with SHA-512).
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}

-- As Arch Linux builds it: the CMake modules, find modules, KDE modules
-- and toolchain files, with the reference as manual pages, HTML and a Qt
-- Help file (Sphinx; qhelpgenerator from @main/kde/qt6-tools). Upstream's
-- tests need Qt and KDE projects to configure against; Arch Linux does not
-- run them either, so a small project using the staged modules is
-- configured instead.
--   main: share/ECM and the manual pages
--   docs: the HTML reference and the Qt Help file

-- First build: while true, the build goes without @main/kde/qt6-tools
-- (Qt is built with this package's modules, a cycle among packages never
-- published before): the docs sub-package has no Qt Help file
-- (-DBUILD_QTHELP_DOCS=OFF). The dependencies only the full build has are
-- wrapped in full_build_only(...), last in their lists. Set false after
-- the first publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "extra-cmake-modules",
	repo = "main/kde",
	version = version,
	revision = "1",
	description = "Extra modules and scripts for CMake",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/extra-cmake-modules",
	license = "BSD-3-Clause AND BSD-2-Clause AND MIT AND CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		docs = {},
	},
	sub_provides = {
		main = {},
		docs = {},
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
			files = { "/usr/share/ECM/cmake/ECMConfig.cmake" },
			hints = {
				dnf = "extra-cmake-modules",
				pacman = "extra-cmake-modules",
				apt = "extra-cmake-modules",
			},
		},
	},
	tags = { "cmake", "build-system", "kde", "frameworks" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/extra-cmake-modules-"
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
					"zoi:@core/python",
					"zoi:@core/python/sphinx",
					-- qhelpgenerator, for the Qt Help file
					full_build_only("zoi:@main/kde/qt6-tools:dev"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/cmake",
				},
			},
			docs = {},
		},
	},
})

local src = "extra-cmake-modules-" .. version
local docs_files = { "usr/share/doc/ECM" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_HTML_DOCS=ON",
			"-DBUILD_MAN_DOCS=ON",
			first_build and "-DBUILD_QTHELP_DOCS=OFF" or "-DBUILD_QTHELP_DOCS=ON",
			"-DBUILD_TESTING=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(docs_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/BSD-2-Clause.txt")
	zlicense(src .. "/LICENSES/MIT.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A project finds the staged ECM by version and uses two of its
		-- modules.
		main = [[
			test -f "$ROOT/usr/share/ECM/cmake/ECMConfig.cmake"
			test -f "$ROOT/usr/share/ECM/find-modules/FindWaylandScanner.cmake"
			test -f "$ROOT/usr/share/ECM/kde-modules/KDEInstallDirs6.cmake"
			ls "$ROOT"/usr/share/man/man7/ecm*.7* >/dev/null
			rm -rf ecm-test && mkdir -p ecm-test
			cat > ecm-test/CMakeLists.txt <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(ecmtest NONE)
find_package(ECM "${VER}" REQUIRED NO_MODULE)
list(APPEND CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(ECMSetupVersion)
ecm_setup_version(1.2.3 VARIABLE_PREFIX ECMTEST)
if(NOT ECMTEST_VERSION STREQUAL "1.2.3")
  message(FATAL_ERROR "ecm_setup_version")
endif()
EOF
			cmake -S ecm-test -B ecm-test/build -DVER="$VER" -DECM_DIR="$ROOT/usr/share/ECM/cmake"
		]],
		docs = [[
			test -s "$ROOT/usr/share/doc/ECM/html/index.html"
			# No Qt Help file on the first build (no qhelpgenerator).
			if [ "$FIRST_BUILD" = 0 ]; then
				test -s "$ROOT/usr/share/doc/ECM/ExtraCMakeModules.qch"
			fi
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version, FIRST_BUILD = first_build and "1" or "0" })
	end
	return true
end
