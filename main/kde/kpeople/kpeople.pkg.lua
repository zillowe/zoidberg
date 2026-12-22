local version = ZOI.VERSION or "6.33.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"2006d54134ea555832c8da783426d9d76f2ad4093af3f87f4f5bf4c82b8f0ed77f43973c00a931fb554395eeb8395cc2eff9708e550fd95c3496cc4714dc8c22"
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
	"LGPL-2.1-or-later",
}

-- KPeople: contacts aggregated per person, with the vCard data source,
-- widgets and QML module.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them);
-- personsmodeltest, which fails, is left out (as Alpine Linux).
--   main: the libraries, plugins, QML modules and data
--   dev:  the headers, .so links and CMake package

metadata({
	name = "kpeople",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library that provides access to all contacts and the people who hold them",
	website = "https://develop.kde.org/products/frameworks/",
	git = "https://invent.kde.org/frameworks/kpeople",
	license = "BSD-3-Clause AND CC0-1.0 AND LGPL-2.1-or-later",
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
		main = {
			"libKF6People.so",
			"libKF6PeopleBackend.so",
			"libKF6PeopleWidgets.so",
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
			libs = { "libKF6People.so.6" },
			hints = { dnf = "kf6-kpeople", pacman = "kpeople" },
		},
	},
	tags = { "kde", "kf6", "frameworks", "qt", "library", "contacts", "pim" },
	sources = {
		{
			url = "https://download.kde.org/stable/frameworks/"
				.. version:match("^%d+%.%d+")
				.. "/kpeople-"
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
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/kcontacts",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kitemviews",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcontacts:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kpeople",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
				},
			},
		},
	},
})

local src = "kpeople-" .. version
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
		local skip = "personsmodeltest"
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
			test -e "$ROOT/usr/lib/libKF6People.so.6"
			test -e "$ROOT/usr/lib/libKF6PeopleBackend.so.6"
			test -e "$ROOT/usr/lib/libKF6PeopleWidgets.so.6"
			readelf -d "$ROOT/usr/lib/libKF6People.so.6" | grep -q 'libQt6Sql'
			test -f "$ROOT/usr/lib/qt6/plugins/kpeople/datasource/KPeopleVCard.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/people/qmldir"
			test ! -e "$ROOT/usr/lib/libKF6People.so"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KF6/KPeople"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6People/KF6PeopleConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6People.so"
			test -L "$ROOT/usr/lib/libKF6PeopleBackend.so"
			test -L "$ROOT/usr/lib/libKF6PeopleWidgets.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
