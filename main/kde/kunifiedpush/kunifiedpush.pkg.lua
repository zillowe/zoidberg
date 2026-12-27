local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"ef77b895f42770a00310ed02687f4bc8c81a7a87f3bf9e78d825b04b3310a723dd7cb8babc50bad4faa58ec39327b52f2dafc359728b920fe7621eee860f9c8d"
-- KDE Gear's release managers (listed by Arch Linux), the copies
-- @main/kde/kaccounts-integration uses.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"LICENSES/BSD-2-Clause.txt",
	"LICENSES/BSD-3-Clause.txt",
	"LICENSES/CC0-1.0.txt",
	"LICENSES/LGPL-2.0-or-later.txt",
}

-- KUnifiedPush, KDE's UnifiedPush client library, the push notification
-- distributor (for ntfy, Gotify, Nextcloud and Autopush servers) and its System
-- Settings module, as Arch Linux builds it. Upstream's tests run in test()
-- (Arch Linux does not run them).
--   main: the library, programs, plugins and data
--   dev:  headers, .so links and the CMake package

metadata({
	name = "kunifiedpush",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "UnifiedPush client components",
	website = "https://www.kde.org",
	git = "https://invent.kde.org/libraries/kunifiedpush",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND LGPL-2.0-or-later",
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
		main = { "kunifiedpush-distributor" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKUnifiedPush.so",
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
			libs = { "libKUnifiedPush.so.1" },
			hints = { dnf = "kunifiedpush", pacman = "kunifiedpush" },
		},
	},
	tags = { "kde", "qt6", "push-notifications", "unifiedpush", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kunifiedpush-"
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
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/tools:dev",
					"zoi:@main/kde/qt6/websockets:dev",
					"zoi:@main/kde/solid:dev",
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
					"zoi:@core/openssl",
					"zoi:@main/kde/kcmutils",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/kcrash",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6/websockets",
					"zoi:@main/kde/solid",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/kcmutils:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kunifiedpush",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/websockets:dev",
					"zoi:@main/kde/solid:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
		},
	},
})

local src = "kunifiedpush-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKUnifiedPush.so",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=ON" })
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
		zlicense(src .. "/" .. l)
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, on Qt's offscreen platform with a private
			# session bus, on Qt's offscreen platform with a private home and
			# runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# One at a time: two of them register the same name on the bus.
			dbus-run-session -- ctest --test-dir build --output-on-failure -j1
			# The staged files.
			test -e "$ROOT/usr/lib/libKUnifiedPush.so.1"
			readelf -d "$ROOT/usr/lib/libKUnifiedPush.so.1" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kunifiedpush-distributor"
			test -f "$ROOT/usr/lib/qt6/plugins/plasma/kcms/systemsettings/kcm_push_notifications.so"
			test -f "$ROOT/usr/share/applications/kcm_push_notifications.desktop"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKUnifiedPush.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KUnifiedPush/kunifiedpush/connector.h"
			test -f "$ROOT/usr/lib/cmake/KUnifiedPush/KUnifiedPushConfig.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KUnifiedPush/KUnifiedPushConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKUnifiedPush.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
