local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"936b2af8b3a18d027e76302ab7e4a8b8161d30f52dcbfe1b44c1c946da44a6b549ef446c74a4232ebccc0d4ecd9379db73057aceac4e46e762dfc4c37f4141ad"
-- KDE Frameworks' release managers (listed by Arch Linux), the keys
-- @main/kde/extra-cmake-modules uses.
local signing_keys = {
	"53E6B47B45CEA3E0D5B7457758D0EE648A48B3BB", -- David Faure
	"90A968ACA84537CC27B99EAF2C8DF587A6D4AAC1", -- Nicolas Fella
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-2.1-or-later",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
	"bzip2-1.0.6",
}

-- Baloo, KDE's file indexing and search framework, as Arch Linux builds
-- it: the indexer service (baloo_file, its extractor and idle monitor,
-- started by systemd user units), the balooctl6/baloosearch6/balooshow6
-- tools, the KIO workers (baloosearch, tags, timeline), the kded module
-- and the QML bindings.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them);
-- filewatchtest, fileindexerconfigtest and kinotifytest are left out, as
-- Alpine Linux leaves them out.
--   main: the libraries, programs, plugins, QML modules and data
--   dev:  the headers, .so links, CMake package and pkg-config file

metadata({
	name = "baloo",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A framework for searching and managing metadata",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/baloo",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-2.1-or-later AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL AND bzip2-1.0.6",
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
		main = { "balooctl6", "baloosearch6", "balooshow6" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6Baloo.so",
			"libKF6BalooEngine.so",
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
			libs = { "libKF6Baloo.so.6" },
			hints = { dnf = "kf6-baloo", pacman = "baloo" },
		},
	},
	tags = { "kde", "kf6", "frameworks", "qt", "library", "search", "indexing", "metadata" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/baloo-"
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
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/lmdb",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidletime:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/solid:dev",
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
					"zoi:@core/lmdb",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kdbusaddons",
					"zoi:@main/kde/kfilemetadata",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kidletime",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/solid",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/baloo",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidletime:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
})

local src = "baloo-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6*.so",
	"usr/lib/pkgconfig",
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
		local skip = "filewatchtest|fileindexerconfigtest|kinotifytest"
		sh.run(
			[[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				dbus-run-session -- ctest --test-dir build --output-on-failure ${SKIP:+-E "$SKIP"}
		]],
			{ SKIP = skip }
		)
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libKF6Baloo.so.6"
			test -e "$ROOT/usr/lib/libKF6BalooEngine.so.6"
			readelf -d "$ROOT/usr/lib/libKF6BalooEngine.so.6" | grep -q 'liblmdb'
			test -x "$ROOT/usr/bin/balooctl6"
			test -x "$ROOT/usr/bin/baloosearch6"
			test -x "$ROOT/usr/bin/balooshow6"
			test -x "$ROOT/usr/lib/kf6/baloo_file"
			test -x "$ROOT/usr/lib/kf6/baloo_file_extractor"
			test -x "$ROOT/usr/lib/kf6/baloo_idle_monitor"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/baloosearchmodule.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/baloosearch.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/kio/tags.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/baloo/qmldir"
			test ! -e "$ROOT/usr/lib/libKF6Baloo.so"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KF6/Baloo"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6Baloo/KF6BalooConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6Baloo.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion KF6Baloo)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
