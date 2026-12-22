local version = ZOI.VERSION or "2.3.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDAB's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512sums) and Arch Linux's sha256sums. Arch Linux checks the
-- signature with KDAB's product key, whose user ID is bound with SHA-1,
-- which Zoi does not accept, so the tarball is pinned by its hash.
local sha512 =
	"5903a793550d206dafcc9683c86b3e4098294ce86ecc535304cae27994c8675f037e93daad1f22a920f32772076ace1c95d30428473da2515dafee516ebd199e"
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"GPL-2.0-only",
	"LicenseRef-Microsoft",
	"LicenseRef-Novell",
	"LicenseRef-OASIS",
	"LicenseRef-SportingExchange",
	"MIT",
	"W3C",
}

-- KD SOAP, KDAB's Qt SOAP client and server libraries with the kdwsdl2cpp
-- code generator, built for Qt 6 as Arch Linux builds it (Arch Linux's
-- kdsoap-qt6). @main/kde/kdsoap-ws-discovery-client builds on it.
-- Alpine Linux does not run upstream's tests (some need the network), so
-- test() checks the staged files.
--   main: the client and server libraries
--   dev:  the headers, .so links, CMake package, qmake modules and the
--         kdwsdl2cpp-qt6 code generator

metadata({
	name = "kdsoap",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt-based client-side and server-side SOAP component",
	website = "https://github.com/KDAB/KDSoap",
	git = "https://github.com/KDAB/KDSoap",
	license = "MIT AND BSD-3-Clause AND GPL-2.0-only AND LicenseRef-Microsoft AND LicenseRef-Novell AND LicenseRef-OASIS AND LicenseRef-SportingExchange AND W3C",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Klarälvdalens Datakonsult AB (KDAB)",
		website = "https://www.kdab.com/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "kdwsdl2cpp-qt6" },
	},
	sub_provides = {
		main = {
			"libkdsoap-qt6.so",
			"libkdsoap-server-qt6.so",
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
			libs = { "libkdsoap-qt6.so.2" },
			hints = { dnf = "kdsoap6", pacman = "kdsoap-qt6" },
		},
	},
	tags = { "qt6", "library", "soap", "network", "web-services" },
	sources = {
		{
			url = "https://github.com/KDAB/KDSoap/releases/download/kdsoap-"
				.. version
				.. "/kdsoap-"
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
					"zoi:@core/ninja",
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
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kdsoap",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kdsoap-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libkdsoap-qt6.so",
	"usr/lib/libkdsoap-server-qt6.so",
	"usr/lib/qt6/mkspecs",
	"usr/bin/kdwsdl2cpp-qt6",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDSoap_TESTS=OFF",
			"-DKDSoap_QT6=ON",
			"-DKDSoap_EXAMPLES=OFF",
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
			test -e "$ROOT/usr/lib/libkdsoap-qt6.so.2"
			test -e "$ROOT/usr/lib/libkdsoap-server-qt6.so.2"
			readelf -d "$ROOT/usr/lib/libkdsoap-qt6.so.2" | grep -q 'libQt6Network'
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/bin/kdwsdl2cpp-qt6"
		]],
		dev = [[
			test -x "$ROOT/usr/bin/kdwsdl2cpp-qt6"
			test -f "$ROOT/usr/include/KDSoapClient-Qt6/KDSoapClient/KDSoapClientInterface.h"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KDSoap-qt6/KDSoap-qt6ConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libkdsoap-qt6.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
