local version = ZOI.VERSION or "51.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature for
-- it (Arch Linux builds the git tag signed by Marek Kasik, which needs a
-- checkout, and checks out gtk-frdp; the tarball carries the gtk-frdp
-- subproject).
local sha512 =
	"9c997acd5c9cef03a47f4a0b463bac0862ff13d1c266bc812f50286e6a510dc27f8c7e6f3023e0dd39769b7c65feef54c75a7ed60177cda5ba465592ec86a7f0"
local series = version:match("^(%d+)")
-- Upstream commits after 51.0 that Arch Linux cherry-picks: 188b8fb0 (Danish
-- translation) and 3786f429 (command-line options parsed by GApplication).
local patches = {
	"188b8fb05f9710336be190eae9468fdbfc36fb73.patch",
	"3786f429f2895a0bfe4399a60362ec145ce8d9fe.patch",
}

-- GNOME Connections, the remote desktop client, as Arch Linux builds
-- gnome-connections: VNC through gtk-vnc (with PulseAudio audio), RDP through
-- the bundled gtk-frdp library on FreeRDP 3 (with clipboard file transfer
-- over FUSE), SPICE through spice-gtk, credentials in libsecret, and the user
-- help. gtk-frdp is installed privately under /usr/lib/gnome-connections.

local sources = {
	{
		url = {
			"https://download.gnome.org/sources/gnome-connections/" .. series .. "/gnome-connections-" .. version .. ".tar.xz",
			"https://ftp.gnome.org/pub/GNOME/sources/gnome-connections/" .. series .. "/gnome-connections-" .. version .. ".tar.xz",
		},
		sha512 = sha512,
	},
}
for _, p in ipairs(patches) do
	table.insert(sources, { path = "patches/" .. p })
end

metadata({
	name = "gnome-connections",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Remote desktop client for the GNOME desktop environment",
	website = "https://apps.gnome.org/Connections/",
	git = "https://gitlab.gnome.org/GNOME/gnome-connections",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Felipe Borges, Marek Kasik and the GNOME Connections contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-connections",
	},
	bins = { "gnome-connections" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gnome-connections", pacman = "gnome-connections", apt = "gnome-connections" },
	},
	tags = { "vala", "gtk", "remote-desktop", "vnc", "rdp", "desktop", "gnome" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/itstool",
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/appstream",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/freerdp:dev",
					"zoi:@main/gnome/gtk-vnc:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/libhandy:dev",
					"zoi:@main/gnome/spice-gtk:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fuse3",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/libsecret",
			"zoi:@core/libxml2",
			"zoi:@main/cairo",
			"zoi:@main/dconf",
			"zoi:@main/freerdp",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk-vnc",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/gnome/libhandy",
			"zoi:@main/gnome/spice-gtk",
		},
	},
})

local src = "gnome-connections-" .. version

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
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
	sh.run(
		[[
		bin="$ROOT/usr/bin/gnome-connections"
		test -x "$bin"
		readelf -d "$bin" | grep -q 'libgtk-vnc-2.0'
		readelf -d "$bin" | grep -q 'libspice-client-gtk-3.0'
		lib=$(ls "$ROOT"/usr/lib/gnome-connections/libgtk-frdp-*.so* | head -1)
		readelf -d "$lib" | grep -q 'libfreerdp3'
		test -f "$ROOT/usr/share/applications/org.gnome.Connections.desktop"
		test -f "$ROOT/usr/share/metainfo/org.gnome.Connections.metainfo.xml"
		test -f "$ROOT/usr/share/help/C/gnome-connections/index.page"
	]]
	)
	return true
end
