local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"325fbfd58a900f35c765e45b5d83436361010f2a29ac2195077fc4b27b7fef3fc8d262f0c38725228f0a91fa21a75409ce594376ce3772ba1dd87a4e8d4c5094"
-- KDE Gear's release managers (listed by Arch Linux), the copies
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
	"GFDL-1.2-or-later",
	"GPL-2.0-or-later",
	"LGPL-2.0-or-later",
	"MIT",
}

-- KMail's account wizard (accountwizard), as Arch Linux builds it. Upstream's
-- tests run in test() (Arch Linux does not run them).

metadata({
	name = "kmail-account-wizard",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KMail account wizard",
	website = "https://kontact.kde.org",
	git = "https://invent.kde.org/pim/kmail-account-wizard",
	license = "BSD-3-Clause AND CC0-1.0 AND GFDL-1.2-or-later AND GPL-2.0-or-later AND LGPL-2.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = {
		"accountwizard",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/bin/accountwizard" },
		hints = { dnf = "kmail-account-wizard", pacman = "kmail-account-wizard" },
	},
	tags = { "kde", "qt6", "pim", "email", "application" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/kmail-account-wizard-"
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
					"zoi:@main/kde/akonadi:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcodecs:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kconfigwidgets:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdoctools:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kidentitymanagement:dev",
					"zoi:@main/kde/kirigami-addons:dev",
					"zoi:@main/kde/kirigami:dev",
					"zoi:@main/kde/kmailtransport:dev",
					"zoi:@main/kde/kmime:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-declarative:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/akonadi",
			"zoi:@main/kde/kcodecs",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kconfigwidgets",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kiconthemes",
			"zoi:@main/kde/kidentitymanagement",
			"zoi:@main/kde/kirigami",
			"zoi:@main/kde/kirigami-addons",
			"zoi:@main/kde/kmailtransport",
			"zoi:@main/kde/kmime",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-declarative",
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
		},
	},
})

local src = "kmail-account-wizard-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=ON" })
		cmake.build("build")
	end)
end

function package(args)
	cmake.install("build")

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them, on a private session
			# bus, on Qt's offscreen platform with a private home and runtime
			# directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			dbus-run-session -- ctest --test-dir build --output-on-failure --timeout 120 -j"$(nproc)" -E 'akonadi-(mysql|sqlite)-accountconfigurationtest|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -x "$ROOT/usr/bin/accountwizard"
			test -f "$ROOT/usr/share/applications/org.kde.accountwizard.desktop"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
