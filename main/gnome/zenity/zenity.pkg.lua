local version = ZOI.VERSION or "4.2.2"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Gentoo's Manifest (sha512). GNOME publishes no signature for it (Arch
-- Linux builds the signed git tag, which needs a checkout).
local sha512 =
	"383ca702e096b1ac1b26db431aa9c3c78b2e4ce62c2a8ea60d7f40ca8ed86095b73cc17d96590c7bf51916447e5533caef18ae9d524e6cf365cba13a544d72ec"
local series = version:match("^(%d+%.%d+)")

-- Zenity shows GTK 4 / libadwaita dialogs (questions, entries, file
-- choosers, lists, progress bars, notifications) from shell scripts;
-- Steam, Wine's winetricks and many scripts call it. Built as Arch Linux
-- builds it: the manual page (help2man), the user help (yelp-tools),
-- upstream's tests, the help pages hard-linked where identical. Left off,
-- as in Arch: WebKitGTK support (--text-info --html), which would make
-- @main/gnome/webkitgtk a dependency of every script dialog for one
-- option.

metadata({
	name = "zenity",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Display graphical dialog boxes from shell scripts",
	website = "https://gitlab.gnome.org/GNOME/zenity",
	git = "https://gitlab.gnome.org/GNOME/zenity",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Glynn Foster, Logan Rathbone and the GNOME contributors",
		website = "https://gitlab.gnome.org/GNOME/zenity",
	},
	bins = { "zenity" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "zenity" },
		hints = { dnf = "zenity", pacman = "zenity", apt = "zenity" },
	},
	tags = { "c", "gtk", "dialog", "scripting", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/zenity/" .. series .. "/zenity-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/zenity/" .. series .. "/zenity-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/help2man",
					"zoi:@core/itstool",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/util-linux",
					"zoi:@core/xz",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/yelp-tools",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/pango",
		},
	},
})

local src = "zenity-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dwebkitgtk=false" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	-- As Arch Linux: identical help pages hard-linked.
	sh.run([[hardlink -c "$ROOT/usr/share/help"]])
	zlicense(src .. "/COPYING")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged
	-- program: its version without a display, its libraries, manual and
	-- help.
	meson.test("build")
	sh.run(
		[[
		Z="$ROOT/usr/bin/zenity"
		"$Z" --version | grep -F "$VER"
		readelf -d "$Z" | grep -q 'libadwaita-1'
		readelf -d "$Z" | grep -q 'libgtk-4'
		ls "$ROOT"/usr/share/man/man1/zenity.1* >/dev/null
		test -f "$ROOT/usr/share/help/C/zenity/index.page"
	]],
		{ VER = version }
	)
	return true
end
