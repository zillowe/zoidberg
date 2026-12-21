local version = ZOI.VERSION or "50.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"9e759c7d03adcc4826adeae12020e7b90c9d7512c663a241ac72d3c77b66f2c22d1f4c907735b1b709479ef642c24c23b7a45f8c86c18fb0d974cff31c43edde"
local series = version:match("^(%d+)")
-- Arch Linux's patches (from upstream merge requests).
local patches = {
	"0001-gl-application-Add-CTRL-Q-to-quit.patch",
	"0002-gl-window-Fix-GtkInfoBar-being-blank.patch",
	"0003-Fix-crash-when-invalid-journal-opened.patch",
	"0004-Add-new-window-command-line-option.patch",
}

-- GNOME Logs, the systemd journal viewer, as Arch Linux builds gnome-logs:
-- libsystemd's journal API, the man page (DocBook XSL) and the user help,
-- with Arch Linux's four patches (Ctrl+Q quits, a blank info bar, a crash
-- on an invalid journal file, a --new-window option).

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gnome-logs/" .. series .. "/gnome-logs-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gnome-logs/" .. series .. "/gnome-logs-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "gnome-logs",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A log viewer for the systemd journal",
	website = "https://apps.gnome.org/Logs/",
	git = "https://gitlab.gnome.org/GNOME/gnome-logs",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David King and the GNOME Logs contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-logs",
	},
	bins = { "gnome-logs" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-logs", pacman = "gnome-logs", apt = "gnome-logs" },
	},
	tags = { "c", "gtk", "logs", "systemd", "desktop", "gnome" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/itstool",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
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
			"zoi:@core/systemd:libs",
			"zoi:@main/dconf",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/gnome/libadwaita",
			"zoi:@main/gsettings-desktop-schemas",
			"zoi:@main/pango",
		},
	},
})

local src = "gnome-logs-" .. version

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dman=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the desktop entry,
	-- AppStream and schema checks), then the staged files.
	meson.test("build")
	sh.run([[
		test -x "$ROOT/usr/bin/gnome-logs"
		readelf -d "$ROOT/usr/bin/gnome-logs" | grep -q 'libsystemd'
		test -f "$ROOT/usr/share/man/man1/gnome-logs.1"
		test -f "$ROOT/usr/share/applications/org.gnome.Logs.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Logs.metainfo.xml"
		test -f "$ROOT/usr/share/dbus-1/services/org.gnome.Logs.service"
		test -f "$ROOT/usr/share/help/C/gnome-logs/index.page"
	]])
	return true
end
