local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"adbbeeffb8b1463d5e00499e441553faf9f0fd809a22a84c49291d0566ffa2bb8581074b5544e29ca9856d1d337e46bd69f925bca86f4867880a5b0c9fa4702f"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key (its user IDs are bound with SHA-1) and Marco
-- Martin's (DSA-1024), which Zoi does not accept.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- KRdp, Plasma's remote desktop server, as Arch Linux builds it: the
-- KRdp library (FreeRDP 3's server API, screen capture through
-- KPipeWire, input through libei), krdpserver with its systemd user
-- unit and the settings module. Its tests are not built, as Arch Linux;
-- the staged files are checked.
--   main: everything else
--   dev:  the .so link and CMake package

metadata({
	name = "krdp",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library and examples for creating an RDP server",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/krdp",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "krdpserver" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKRdp.so",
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
			libs = { "libKRdp.so.6" },
			hints = { dnf = "krdp", pacman = "krdp" },
		},
	},
	tags = { "kde", "plasma", "rdp", "remote-desktop", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/krdp-"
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
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@main/freerdp:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kpipewire:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/plasma-wayland-protocols",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/libei",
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
					"zoi:@core/libxkbcommon",
					"zoi:@core/pam",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@main/freerdp",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kguiaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/kirigami-addons",
					"zoi:@main/kde/kpipewire",
					"zoi:@main/kde/kstatusnotifieritem",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/qtkeychain-qt6",
					"zoi:@main/libei",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/krdp",
					-- Its CMake package looks for it.
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "krdp-" .. version
local dev_files = {
	"usr/lib/cmake",
	"usr/lib/libKRdp.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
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
			test -x "$ROOT/usr/bin/krdpserver"
			test -e "$ROOT/usr/lib/libKRdp.so.6"
			readelf -d "$ROOT/usr/lib/libKRdp.so.6" | grep -q "libfreerdp-server3\.so"
			test -f "$ROOT/usr/lib/systemd/user/app-org.kde.krdpserver.service"
			test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings/kcm_krdpserver.so"
			test ! -e "$ROOT/usr/lib/libKRdp.so"
		]],
		dev = [[
			test -f "$ROOT/usr/lib/cmake/KRdp/KRdpConfig.cmake"
			test -L "$ROOT/usr/lib/libKRdp.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
