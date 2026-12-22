local version = ZOI.VERSION or "46.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"e2b6b6e793e5ad0ca3c22704ccb9ae420acbe41d237eb9aabbda51a47dd3d452daa4f71f07edb37157a03cd2faf76338f80b9044f5d0ff546e74196005ba30bb"
local series = version:match("^(%d+)")
-- Arch Linux's patches (from upstream merge requests).
local patches = {
	"0001-Raise-existing-window-instead-of-opening-new-one-on-.patch",
	"0002-Set-prgname-to-application-ID.patch",
}

-- GNOME Disks, as Arch Linux builds gnome-disk-utility: GTK 3 with
-- libhandy, UDisks 2, disk image creation and restore (liblzma), DVD
-- reading for images (libdvdread), LUKS passphrases (libsecret,
-- libpwquality), logind inhibitors (libsystemd), the gnome-settings-daemon
-- plugin that warns about failing disks (gsd-disk-utility-notify, with its
-- autostart entry), the man pages (DocBook XSL), and Arch Linux's two
-- patches (raise the existing window on activation, prgname set to the
-- application ID).

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gnome-disk-utility/"
				.. series
				.. "/gnome-disk-utility-"
				.. version
				.. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gnome-disk-utility/"
				.. series
				.. "/gnome-disk-utility-"
				.. version
				.. ".tar.xz",
		},
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "gnome-disk-utility",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Disk Management Utility for GNOME",
	website = "https://apps.gnome.org/DiskUtility/",
	git = "https://gitlab.gnome.org/GNOME/gnome-disk-utility",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Zeuthen and the GNOME Disks contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-disk-utility",
	},
	bins = { "gnome-disks", "gnome-disk-image-mounter" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-disk-utility", pacman = "gnome-disk-utility", apt = "gnome-disk-utility" },
	},
	tags = { "c", "gtk", "disks", "storage", "desktop", "gnome" },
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
					"zoi:@core/libcanberra:gtk3",
					"zoi:@core/libdvdread:dev",
					"zoi:@core/libpwquality",
					"zoi:@core/libsecret",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/xz",
					"zoi:@main/appstream",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/libhandy:dev",
					"zoi:@main/libnotify:dev",
					"zoi:@main/udisks2",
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
			"zoi:@core/libcanberra:gtk3",
			"zoi:@core/libdvdread",
			"zoi:@core/libpwquality",
			"zoi:@core/libsecret",
			-- As Arch Linux (partitioning tools for the UDisks operations).
			"zoi:@core/parted",
			"zoi:@core/systemd:libs",
			"zoi:@core/xz",
			"zoi:@main/at-spi2-core",
			"zoi:@main/cairo",
			"zoi:@main/dconf",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/gnome/libhandy",
			"zoi:@main/libnotify",
			"zoi:@main/pango",
			"zoi:@main/udisks2",
		},
	},
})

local src = "gnome-disk-utility-" .. version

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dlogind=libsystemd", "-Dgsd_plugin=true", "-Dman=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check(): the AppStream check), then
	-- the staged files.
	meson.test("build")
	sh.run([[
		bin="$ROOT/usr/bin/gnome-disks"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libudisks2'
		readelf -d "$bin" | grep -q 'libhandy-1'
		readelf -d "$bin" | grep -q 'libdvdread'
		test -x "$ROOT/usr/bin/gnome-disk-image-mounter"
		test -x "$ROOT/usr/lib/gsd-disk-utility-notify"
		test -f "$ROOT/etc/xdg/autostart/org.gnome.SettingsDaemon.DiskUtilityNotify.desktop"
		test -f "$ROOT/usr/share/man/man1/gnome-disks.1"
		test -f "$ROOT/usr/share/man/man1/gnome-disk-image-mounter.1"
		test -f "$ROOT/usr/share/applications/org.gnome.DiskUtility.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.DiskUtility.appdata.xml"
	]])
	return true
end
