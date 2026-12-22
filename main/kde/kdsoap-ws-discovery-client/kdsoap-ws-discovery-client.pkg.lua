local version = ZOI.VERSION or "0.4.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512)
-- and Alpine Linux's APKBUILD, and the release is checked against its
-- signature, made with the key Arch Linux lists.
local sha512 =
	"485e0319d986743183e82dd3a7576f0fc473122867e5e820a57f63b2fa2fde0721d8a7ee30d4399c01b11b51634db452174841a887b6685db9ab33e310866dda"
-- Jonathan Esk-Riddell's key, the copy @main/kde/plasma-systemmonitor uses.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC0-1.0",
	"GPL-3.0-or-later",
	"LicenseRef-OASIS",
	"LicenseRef-WS-Addressing",
	"LicenseRef-WS-Discovery",
	"W3C",
}

-- A WS-Discovery client library on @main/kde/kdsoap, built for Qt 6 as Arch
-- Linux builds it, with the Doxygen API documentation. kio-extras' SMB
-- worker uses it to find Windows (WSD) shares.
-- Alpine Linux does not run upstream's tests, so test() checks the staged
-- files.
--   main: the library
--   dev:  the headers, .so link, CMake package and HTML API documentation

metadata({
	name = "kdsoap-ws-discovery-client",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "WS-Discovery client library based on KDSoap",
	website = "https://invent.kde.org/libraries/kdsoap-ws-discovery-client",
	git = "https://invent.kde.org/libraries/kdsoap-ws-discovery-client",
	license = "CC0-1.0 AND GPL-3.0-or-later AND LicenseRef-OASIS AND LicenseRef-WS-Addressing AND LicenseRef-WS-Discovery AND W3C",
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
		main = { "libKDSoapWSDiscoveryClient.so" },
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
			libs = { "libKDSoapWSDiscoveryClient.so.0" },
			hints = { dnf = "kdsoap-ws-discovery-client", pacman = "kdsoap-ws-discovery-client" },
		},
	},
	tags = { "kde", "qt6", "library", "network", "discovery", "soap" },
	sources = {
		{
			url = "https://download.kde.org/stable/kdsoap-ws-discovery-client/kdsoap-ws-discovery-client-"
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
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kdsoap:dev",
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
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/kdsoap",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kdsoap-ws-discovery-client",
					"zoi:@main/kde/kdsoap:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kdsoap-ws-discovery-client-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKDSoapWSDiscoveryClient.so",
	"usr/share/doc/KDSoapWSDiscoveryClient",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=OFF",
			"-DQT_MAJOR_VERSION=6",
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
			test -e "$ROOT/usr/lib/libKDSoapWSDiscoveryClient.so.0"
			readelf -d "$ROOT/usr/lib/libKDSoapWSDiscoveryClient.so.0" | grep -q 'libkdsoap-qt6'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKDSoapWSDiscoveryClient.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KDSoapWSDiscoveryClient/WSDiscoveryClient"
			test -f "$ROOT/usr/include/KDSoapWSDiscoveryClient/WSDiscoveryProbeJob"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KDSoapWSDiscoveryClient/KDSoapWSDiscoveryClientConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKDSoapWSDiscoveryClient.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
