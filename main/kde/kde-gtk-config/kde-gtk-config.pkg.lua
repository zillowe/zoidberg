local version = ZOI.VERSION or "6.8.4"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature, made with a key Arch
-- Linux lists.
local sha512 =
	"b6308c79217deaa0dab9df0cacbeb86ee9b94fea83038bfba08604d86c641f00aa965c3e7ecd2b98507daba8a6979ea36af3a6383f51c6885591147cffba979f"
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
	"BSD-2-Clause",
	"BSD-3-Clause",
	"CC0-1.0",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-only",
	"LicenseRef-KDE-Accepted-GPL",
}

-- The kded module that applies Plasma's fonts, icons, cursors, colours and
-- window decorations to GTK applications (through xsettingsd, GSettings and
-- the GTK portal), with the GTK 3 decoration preview helper, as Arch Linux
-- builds it.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.

metadata({
	name = "kde-gtk-config",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Syncs KDE settings to GTK applications",
	website = "https://kde.org/plasma-desktop/",
	git = "https://invent.kde.org/plasma/kde-gtk-config",
	license = "BSD-2-Clause AND BSD-3-Clause AND CC0-1.0 AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-only AND LicenseRef-KDE-Accepted-GPL",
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
		files = { "usr/lib/qt6/plugins/kf6/kded/gtkconfig.so" },
		hints = { dnf = "kde-gtk-config", pacman = "kde-gtk-config" },
	},
	tags = { "kde", "plasma", "qt", "gtk", "integration", "settings" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma/"
				.. version
				.. "/kde-gtk-config-"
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
					"zoi:@core/glib2:devel",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gsettings-desktop-schemas",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/kdbusaddons:dev",
					"zoi:@main/kde/kdecoration:dev",
					"zoi:@main/kde/kguiaddons:dev",
					"zoi:@main/kde/kwindowsystem:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/sassc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@main/gsettings-desktop-schemas",
			"zoi:@main/kde/kcolorscheme",
			"zoi:@main/kde/kconfig",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/kdbusaddons",
			"zoi:@main/kde/kdecoration",
			"zoi:@main/kde/kguiaddons",
			"zoi:@main/kde/kwindowsystem",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-svg",
			"zoi:@main/xdg-desktop-portal-gtk",
			"zoi:@main/xorg/xsettingsd",
		},
		optional = {
			"zoi:@main/gnome/gtk3: GTK 3 applications support",
		},
	},
})

local src = "kde-gtk-config-" .. version

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DKDE_INSTALL_LIBEXECDIR=lib",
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
	sh.run(
		[[
		test -x "$ROOT/usr/lib/gtk3_preview"
		test -f "$ROOT/usr/lib/qt6/plugins/kf6/kded/gtkconfig.so"
	]],
		{ VER = version }
	)
	return true
end
