local version = ZOI.VERSION or "26.12.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"5742eab136db605586e0fd4b94c7f7fba09f0563f383c4b82da2e9d0082d2f9f5ee56e1ab749ab057a6373483222544cc894d27ff1e42d9ea5a90bb6212aed92"
-- KDE Gear's release managers (listed by Arch Linux). Albert Astals Cid's
-- and Heiko Becker's keys are the copies @main/poppler and
-- @main/kde/polkit-qt6 use; keys.openpgp.org serves Christoph Feck's
-- without a user ID, so that one is keyserver.ubuntu.com's copy.
local signing_keys = {
	"CA262C6C83DE4D2FB28A332A3A6A4DB839EAA6D7", -- Albert Astals Cid
	"F23275E4BF10AFC1DF6914A6DBD2CE893E2D1C87", -- Christoph Feck
	"D81C0CB38EB725EF6691C385BB463350D6EF31EF", -- Heiko Becker
}

-- The KWallet secrets storage extension of @main/kde/signond: online
-- account credentials are kept in the user's wallet. As Arch Linux builds
-- it (upstream has no tests to run; its tests directory is not part of
-- the build), so test() checks the staged plugin.

metadata({
	name = "signon-kwallet-extension",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KWallet integration for signon framework",
	website = "https://invent.kde.org/network/signon-kwallet-extension",
	git = "https://invent.kde.org/network/signon-kwallet-extension",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/signon/extensions/libkeyring-kwallet.so" },
		hints = { dnf = "signon-kwallet-extension", pacman = "signon-kwallet-extension" },
	},
	tags = { "kde", "accounts", "kwallet", "plugin" },
	sources = {
		{
			url = "https://download.kde.org/stable/release-service/"
				.. version
				.. "/src/signon-kwallet-extension-"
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kwallet:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/signond:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/kwallet",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/signond",
		},
	},
})

local src = "signon-kwallet-extension-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DBUILD_TESTING=OFF" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	sh.run([[
		p="$ROOT/usr/lib/signon/extensions/libkeyring-kwallet.so"
		test -f "$p"
		readelf -d "$p" | grep -q 'libKF6Wallet'
		readelf -d "$p" | grep -q 'libsignon-extension'
	]])
	return true
end
