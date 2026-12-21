local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"0a2e29b67d6e2b833e0cdb7854273c2348cfd89ff5416c926ec626cc91df336df91bb7cf9ab6480c37a81a551c9bc99c6562153a50c58d0c3ee9668551d4fb5f"
local series = version:match("^(%d+)")

-- GNOME Text Editor, as Arch Linux builds gnome-text-editor: GtkSourceView 5,
-- spell checking with libspelling, .editorconfig support with
-- editorconfig-core-c, and the user help (Mallard, translated with
-- itstool), with Arch Linux's patch that returns focus to the search entry
-- (upstream commit 5d146cb3, after 51.0). Bug reports go to Zoidberg.

metadata({
	name = "gnome-text-editor",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A simple text editor for the GNOME desktop",
	website = "https://apps.gnome.org/TextEditor/",
	git = "https://gitlab.gnome.org/GNOME/gnome-text-editor",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Hergert and the GNOME Text Editor contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-text-editor",
	},
	bins = { "gnome-text-editor" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-text-editor", pacman = "gnome-text-editor", apt = "gnome-text-editor" },
	},
	tags = { "c", "gtk", "editor", "desktop", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-text-editor/"
					.. series
					.. "/gnome-text-editor-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-text-editor/"
					.. series
					.. "/gnome-text-editor-"
					.. version
					.. ".tar.xz",
			},
			sha512 = sha512,
		},
		{ path = "patches/0001-search-refocus-entry.patch" },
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
					"zoi:@core/itstool",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/editorconfig-core-c:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/gtksourceview5:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libspelling:dev",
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
			"zoi:@main/dconf",
			"zoi:@main/editorconfig-core-c",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/gtksourceview5",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/gnome/libspelling",
			"zoi:@main/pango",
		},
	},
})

local src = "gnome-text-editor-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-search-refocus-entry.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Deditorconfig=enabled",
			"-Dbugreport_url=https://gitlab.com/zillowe/zillwen/zusty/zoidberg/-/issues",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the desktop entry and
	-- AppStream checks), then the staged files.
	meson.test("build")
	sh.run([[
		test -x "$ROOT/usr/bin/gnome-text-editor"
		readelf -d "$ROOT/usr/bin/gnome-text-editor" | grep -q 'libeditorconfig'
		readelf -d "$ROOT/usr/bin/gnome-text-editor" | grep -q 'libspelling-1'
		readelf -d "$ROOT/usr/bin/gnome-text-editor" | grep -q 'libgtksourceview-5'
		test -f "$ROOT/usr/share/applications/org.gnome.TextEditor.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.TextEditor.metainfo.xml"
		glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
		test -f "$ROOT/usr/share/help/C/gnome-text-editor/index.page"
	]])
	return true
end
