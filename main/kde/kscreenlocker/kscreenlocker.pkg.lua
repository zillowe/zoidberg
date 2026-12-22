local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"e592581c961708b2c8f3fb28af5673d496464a8970b72fb62e3ec11518d1e4edcc4a3c0afa91c748fe4efcec867faf9cbf0630c16baee0b9aa4097ee75682639"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key, bound with SHA-1 self-signatures, and Marco
-- Martin's DSA-1024 key, which Zoi rejects; the releases are signed by
-- the keys below.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- KDE's screen locker as Arch Linux builds it: libKScreenLocker (KWin runs
-- it), the greeter and PAM worker, the screen locking KCM and Arch Linux's
-- PAM files for password, fingerprint and smartcard unlocking.
-- The PAM files go to /usr/lib/pam.d as in Arch Linux: Linux-PAM always
-- reads it after /etc/pam.d (PAM_CONFIG_DIST_D in libpam/pam_private.h), so
-- an admin's copy in /etc/pam.d overrides them.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the library, programs, plugins and data
--   dev:  the headers, .so link and CMake packages

metadata({
	name = "kscreenlocker",
	repo = "main/kde",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library and components for secure lock screen architecture",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/kscreenlocker",
	license = "BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-GPL AND LicenseRef-KDE-Accepted-LGPL",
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
		main = { "libKScreenLocker.so" },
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
			libs = { "libKScreenLocker.so.6" },
			hints = { dnf = "kscreenlocker", pacman = "kscreenlocker" },
		},
	},
	tags = { "kde", "plasma", "qt", "lockscreen", "security", "wayland" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/kscreenlocker-"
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
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdeclarative:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/kglobalaccel:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kidletime:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/knotifications:dev",
					"zoi:@main/kde/kpackage:dev",
					"zoi:@main/kde/ksvg:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/kxmlgui:dev",
					"zoi:@main/kde/layer-shell-qt:dev",
					"zoi:@main/kde/libkscreen:dev",
					"zoi:@main/kde/libplasma:dev",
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
					"zoi:@core/pam",
					"zoi:@core/pambase",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/kdeclarative",
					"zoi:@main/kde/kglobalaccel",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kidletime",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kirigami",
					"zoi:@main/kde/knotifications",
					"zoi:@main/kde/kpackage",
					"zoi:@main/kde/ksvg",
					"zoi:@main/kde/kwindowsystem",
					"zoi:@main/kde/kxmlgui",
					"zoi:@main/kde/layer-shell-qt",
					"zoi:@main/kde/libkscreen",
					"zoi:@main/kde/libplasma",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-declarative",
					"zoi:@main/kde/solid",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kscreenlocker",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kscreenlocker-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKScreenLocker.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDE_INSTALL_LIBEXECDIR=/usr/lib",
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
		-- Arch Linux's PAM files (kde.pam, kde-fingerprint.pam and
		-- kde-smartcard.pam from its packaging repository, unchanged).
		sh.run([[
			install -Dm644 "$PKGLUADIR/files/kde.pam" "$ROOT/usr/lib/pam.d/kde"
			install -Dm644 "$PKGLUADIR/files/kde-fingerprint.pam" "$ROOT/usr/lib/pam.d/kde-fingerprint"
			install -Dm644 "$PKGLUADIR/files/kde-smartcard.pam" "$ROOT/usr/lib/pam.d/kde-smartcard"
		]])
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
			test -e "$ROOT/usr/lib/libKScreenLocker.so.6"
			test -x "$ROOT/usr/lib/kscreenlocker_greet"
			test -x "$ROOT/usr/lib/kscreenlocker_worker"
			test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings/kcm_screenlocker.so"
			test -f "$ROOT/usr/lib/qt6/qml/org/kde/kscreenlocker/qmldir"
			grep -q 'system-local-login' "$ROOT/usr/lib/pam.d/kde"
			test -f "$ROOT/usr/lib/pam.d/kde-fingerprint"
			test -f "$ROOT/usr/lib/pam.d/kde-smartcard"
			test ! -e "$ROOT/usr/lib/libKScreenLocker.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/KScreenLocker"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KScreenLocker/KScreenLockerConfigVersion.cmake"
			test -f "$ROOT/usr/lib/cmake/ScreenSaverDBusInterface/ScreenSaverDBusInterfaceConfig.cmake"
			test -L "$ROOT/usr/lib/libKScreenLocker.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
