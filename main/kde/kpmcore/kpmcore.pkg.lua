local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"0525345ad0fe9912f769b7dca3bbb3ea28e17dcecfc00824e96fbbb3540b00620b402cb5e56f7d6818baa2b010a4eab351b17bbd9d683f8419c0891e99fb1288"
-- KDE Gear's release managers (listed by Arch Linux), the keys
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC-BY-4.0",
	"CC0-1.0",
	"GPL-3.0-or-later",
	"MIT",
}

-- KPMcore, the partitioning library behind KDE Partition Manager, as Arch
-- Linux builds it: the sfdisk backend, its polkit-authorized helper
-- (kpmcore_externalcommand, run over D-Bus) and SMART data from
-- smartmontools. The tools for each file system are optional: the ones in
-- core are listed.
-- Upstream's tests run in test() on Qt's offscreen platform, as Alpine
-- Linux's check() runs them (Arch Linux builds without them).
--   main: the library, backend plugin, helper and its D-Bus and polkit files
--   dev:  the headers, .so link and CMake package

metadata({
	name = "kpmcore",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for managing partitions",
	website = "https://invent.kde.org/system/kpmcore",
	git = "https://invent.kde.org/system/kpmcore",
	license = "CC-BY-4.0 AND CC0-1.0 AND GPL-3.0-or-later AND MIT",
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
		main = { "libkpmcore.so" },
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
			libs = { "libkpmcore.so.14" },
			hints = { dnf = "kpmcore", pacman = "kpmcore" },
		},
	},
	tags = { "kde", "qt6", "library", "partitioning", "disk", "system" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kpmcore-"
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/util-linux:libs",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/polkit-qt6:dev",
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
					"zoi:@core/smartmontools",
					"zoi:@core/util-linux:libs",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/polkit-qt6",
					"zoi:@main/kde/qt6-base",
				},
				optional = {
					"zoi:@core/btrfs-progs: Btrfs support",
					"zoi:@core/dosfstools: FAT support",
					"zoi:@core/e2fsprogs: ext2/3/4 support",
					"zoi:@core/exfatprogs: exFAT support",
					"zoi:@core/f2fs-tools: F2FS support",
					"zoi:@core/jfsutils: JFS support",
					"zoi:@core/nilfs-utils: NILFS2 support",
					"zoi:@core/ntfs-3g: NTFS support",
					"zoi:@core/xfsprogs: XFS support",
					"zoi:@core/cryptsetup: LUKS support",
					"zoi:@core/lvm2: LVM support",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kpmcore",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "kpmcore-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libkpmcore.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux: helpers in /usr/lib, not /usr/libexec.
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
		sh.run([[
			rm -rf test-home && mkdir -p test-home/run && chmod 0700 test-home/run
			HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-home/run" QT_QPA_PLATFORM=offscreen \
				dbus-run-session -- ctest --test-dir build --output-on-failure
		]])
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libkpmcore.so.14"
			readelf -d "$ROOT/usr/lib/libkpmcore.so.14" | grep -q 'libblkid'
			test -x "$ROOT/usr/lib/kpmcore_externalcommand"
			test -f "$ROOT/usr/lib/qt6/plugins/kpmcore/pmdummybackendplugin.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kpmcore/pmsfdiskbackendplugin.so"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libkpmcore.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/kpmcore/backend/corebackend.h"
			test -f "$ROOT/usr/include/kpmcore/backend/corebackendmanager.h"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KPMcore/KPMcoreConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libkpmcore.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
