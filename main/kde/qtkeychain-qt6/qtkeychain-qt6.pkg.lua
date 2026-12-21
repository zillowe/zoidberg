local version = ZOI.VERSION or "0.18.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Gentoo's Manifest
-- (SHA512). Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha512 =
	"a6372738e857d5f352b2dfca7737789c129b2e5be9dd5636cd913f1a0bee998cdadd6df319697ac0d307182fa17fe0415825e522babb7ef17b141bf047a3c57c"

-- As Arch Linux builds it: QtKeychain for Qt 6, storing passwords through
-- the Secret Service (libsecret, loaded at run time) or KWallet over
-- D-Bus, with its translations (lrelease from @main/kde/qt6-tools).
--   main: libqt6keychain and the translations
--   dev:  the headers, .so link, CMake package and qmake module file

metadata({
	name = "qtkeychain-qt6",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Provides support for secure credentials storage",
	website = "https://github.com/frankosterfeld/qtkeychain",
	git = "https://github.com/frankosterfeld/qtkeychain",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Frank Osterfeld and the QtKeychain contributors",
		website = "https://github.com/frankosterfeld/qtkeychain",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libqt6keychain.so" },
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
			libs = { "libqt6keychain.so.1" },
			hints = { dnf = "qtkeychain-qt6", pacman = "qtkeychain-qt6", apt = "libqt6keychain1" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "keyring", "secrets" },
	sources = {
		{
			url = "https://github.com/frankosterfeld/qtkeychain/archive/" .. version .. ".tar.gz",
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
					"zoi:@core/glib2:devel",
					"zoi:@core/libsecret",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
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
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					-- loaded at run time for the Secret Service
					"zoi:@core/libsecret",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qtkeychain-qt6",
				},
			},
		},
	},
})

local src = "qtkeychain-" .. version
local dev_files = {
	"usr/include/qt6keychain",
	"usr/lib/libqt6keychain.so",
	"usr/lib/cmake",
	"usr/lib/qt6/mkspecs",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_WITH_QT5=OFF",
			"-DBUILD_TRANSLATIONS=ON",
			"-DLIBSECRET_SUPPORT=ON",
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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libqt6keychain.so.1"
			readelf -d "$ROOT/usr/lib/libqt6keychain.so.1" | grep -q 'libQt6DBus'
			test -s "$ROOT/usr/share/qt6keychain/translations/qtkeychain_de.qm"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6keychain/keychain.h"
			test -f "$ROOT/usr/lib/cmake/Qt6Keychain/Qt6KeychainConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
