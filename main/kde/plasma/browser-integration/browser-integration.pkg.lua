local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"81daf7b71661bfa88e721ceaac0d74b75bfc7dd1623816b78b0fc21ceb88255873a80779cce1730193adc8a39db9d4c4808d755fe4ca0b438bea7381b64d7484"
-- Plasma's release managers, as Arch Linux lists them. Arch Linux also
-- lists David Edmundson's key (its user IDs are bound with SHA-1) and Marco
-- Martin's (DSA-1024), which Zoi does not accept.
local signing_keys = {
	"E0A3EB202F8E57528E13E72FD7574483BB57B18D", -- Jonathan Esk-Riddell
	"58743C0A93487794BC44ECE873C3D7758E7A544A", -- Bhushan Shah
}
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"CC0-1.0",
	"GPL-2.0-or-later",
	"GPL-3.0-or-later",
	"MIT",
}

-- Plasma Browser Integration's host side, as Arch Linux builds it: the
-- native messaging host (media controls, downloads, tabs in KRunner,
-- sharing), its manifests for Firefox-based browsers and (as Arch Linux,
-- -DINSTALL_CHROME_MANIFEST=ON) Chromium, Chrome and Edge, and the kded
-- modules that offer the browser extension. The extension itself comes
-- from the browsers' add-on stores. Upstream ships no automated tests;
-- the staged files are checked.

metadata({
	name = "browser-integration",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Components necessary to integrate browsers into the Plasma Desktop",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/plasma-browser-integration",
	license = "CC0-1.0 AND GPL-2.0-or-later AND GPL-3.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	bins = { "plasma-browser-integration-host" },
	replaces = { "@main/kde/plasma-browser-integration<=6.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "plasma-browser-integration", pacman = "plasma-browser-integration" },
	},
	tags = { "kde", "plasma", "browser", "integration", "desktop" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/plasma-browser-integration-"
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
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kcrash:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kfilemetadata:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kjobwidgets:dev",
					"zoi:@main/kde/krunner:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/kstatusnotifieritem:dev",
					"zoi:@main/kde/plasma/activities:dev",
					"zoi:@main/kde/plasma/workspace:dev",
					"zoi:@main/kde/purpose:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kcrash",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kfilemetadata",
			"zoi:@main/kde/ki18n",
			"zoi:@main/kde/kio",
			"zoi:@main/kde/kjobwidgets",
			"zoi:@main/kde/krunner",
			"zoi:@main/kde/kservice",
			"zoi:@main/kde/kstatusnotifieritem",
			"zoi:@main/kde/plasma/activities",
			"zoi:@main/kde/plasma/workspace",
			"zoi:@main/kde/purpose",
			"zoi:@main/kde/qt6/base",
		},
	},
})

local src = "plasma-browser-integration-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DINSTALL_CHROME_MANIFEST=ON",
			"-DBUILD_TESTING=OFF",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	-- The staged files, and what the programs link.
	sh.run([[
		test -x "$ROOT/usr/bin/plasma-browser-integration-host"
		test -f "$ROOT/usr/lib/mozilla/native-messaging-hosts/org.kde.plasma.browser_integration.json"
		test -f "$ROOT/etc/chromium/native-messaging-hosts/org.kde.plasma.browser_integration.json"
		grep -q "/usr/bin/plasma-browser-integration-host" "$ROOT/usr/lib/mozilla/native-messaging-hosts/org.kde.plasma.browser_integration.json"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/browserintegrationreminder.so"
	]])
	return true
end
