local version = ZOI.VERSION or "0.6.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512), and the release is checked against its signature, made with
-- a key Arch Linux lists.
local sha512 =
	"d8752b020e0f7c85dd885d2c313b2dc5a97892c9913eb430aa405b6e391e84b827abc7fcc1f9e36fee2216713cab1be41fc148ce612ed9ae3e164c5d52e2419a"
-- The signer of this release, one of the keys Arch Linux lists (with
-- Frederik Gladhorn's and Jonathan Esk-Riddell's).
local signing_keys = {
	"39FFA93CAE9C6AFC212AD00202325448204E452A", -- Carl Schwan
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- libqaccessibilityclient, the AT-SPI client library KWin's zoom and focus
-- tracking use, built for Qt 6 (-DQT_MAJOR_VERSION=6) as Arch Linux's
-- libqaccessibilityclient-qt6.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the library and data
--   dev:  the headers, .so link and CMake package

metadata({
	name = "libqaccessibilityclient",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Helper library to make writing accessibility tools easier",
	website = "https://invent.kde.org/libraries/libqaccessibilityclient",
	git = "https://invent.kde.org/libraries/libqaccessibilityclient",
	license = "LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "libqaccessibilityclient-qt6.so" },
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
			libs = { "libqaccessibilityclient-qt6.so.0" },
			hints = { dnf = "libqaccessibilityclient-qt6", pacman = "libqaccessibilityclient-qt6" },
		},
	},
	tags = { "kde", "qt", "accessibility", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/libqaccessibilityclient/libqaccessibilityclient-"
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
					"zoi:@main/at-spi2-core",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/libqaccessibilityclient",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "libqaccessibilityclient-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libqaccessibilityclient-qt6.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DQT_MAJOR_VERSION=6",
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
			test -e "$ROOT/usr/lib/libqaccessibilityclient-qt6.so.0"
			test ! -e "$ROOT/usr/lib/libqaccessibilityclient-qt6.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/QAccessibilityClient6"
			grep -q "$VER" "$ROOT/usr/lib/cmake/QAccessibilityClient6/QAccessibilityClient6ConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libqaccessibilityclient-qt6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
