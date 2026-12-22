local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"de8e5078d24eb2207dc9ce06bf0c07f7a9dcf8c1d90e572dca8d4253f47f2e075dbf1907d497d652f1ef84fe62616fda9a736f5a251df3523dae7c94cc115b56"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-or-later",
	"MIT",
}

-- libktorrent, KTorrent's BitTorrent protocol implementation, as Arch
-- Linux builds it: Qt 6 and KF6, GMP for the encryption handshake,
-- OpenSSL for hashing, Boost (headers). XFS-specific disk preallocation is
-- off, as in Arch Linux's build (xfsprogs is not among its dependencies;
-- the generic posix_fallocate path is used). Upstream's tests are off, as
-- Arch Linux (several need the network); test() checks the staged files.
--   main: libKTorrent6 and its translations
--   dev:  the headers, .so link and CMake package

metadata({
	name = "libktorrent",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A BitTorrent protocol implementation",
	website = "https://apps.kde.org/ktorrent/",
	git = "https://invent.kde.org/network/libktorrent",
	license = "GPL-2.0-or-later AND BSD-3-Clause AND CC0-1.0 AND MIT",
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
		main = { "libKTorrent6.so" },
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
			libs = { "libKTorrent6.so.6" },
			hints = { dnf = "libktorrent", pacman = "libktorrent" },
		},
	},
	tags = { "kde", "qt6", "library", "bittorrent", "p2p", "network" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/libktorrent-"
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
					"zoi:@core/gmp",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@main/boost:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/qt6-base:dev",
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
					"zoi:@core/gmp",
					"zoi:@core/openssl",
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@core/gmp",
					"zoi:@main/boost:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/libktorrent",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "libktorrent-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKTorrent6.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
			"-DCMAKE_INSTALL_LIBEXECDIR=lib",
			"-DBUILD_TESTING=OFF",
			"-DWITH_XFS=OFF",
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
			test -e "$ROOT/usr/lib/libKTorrent6.so.6"
			for lib in libgmp libcrypto libKF6KIOCore libKF6Archive libQt6Network; do
				readelf -d "$ROOT/usr/lib/libKTorrent6.so.6" | grep -q "$lib"
			done
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKTorrent6.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libktorrent/version.h"
			grep -qF "$VER" "$ROOT/usr/lib/cmake/KTorrent6/KTorrent6ConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKTorrent6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
