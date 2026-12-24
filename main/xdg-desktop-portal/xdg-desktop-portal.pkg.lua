local version = ZOI.VERSION or "1.22.2"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with the gvdb and
-- libglnx subprojects in it); the hash matches Fedora's sources file
-- (sha512). The tarball is not signed (Arch Linux builds the signed git
-- tag, which needs a checkout).
local sha512 =
	"810aa4ef1b4bca089e48694e363cb8e4037b07a51e96068aca61f8c856bea9eb6a02ea47174799ef14f096c016432f9d8e8f0d5cddc5fb65dd89092d2ea727a7"

-- The D-Bus portal frontend sandboxed (Flatpak) and unsandboxed
-- applications use for file choosers, screen casting, the document store,
-- notifications and the rest, as Arch Linux builds it: libsystemd, udev
-- (the USB portal), Geoclue (the location portal), PipeWire (screen cast
-- and camera), image and sound validation sandboxed with Bubblewrap, the
-- manual pages (rst2man) and the translations, with Arch Linux's patch
-- (patches/0001) letting the user service start under desktops that do not
-- reach graphical-session.target. The portal implementations come from the
-- desktops (xdg-desktop-portal-gnome, -kde) and from
-- @main/xdg-desktop-portal-gtk.
-- Off:
-- - The HTML documentation: its Sphinx extensions are packaged
--   (@main/python/furo, @main/python/sphinxext-opengraph,
--   @core/python/sphinx-copybutton), but meson only builds it with
--   Flatpak's org.freedesktop.portal.Flatpak.xml (-Dflatpak-interfaces),
--   and Flatpak needs this package at run time, so Flatpak is not a build
--   dependency.
-- Upstream's tests (pytest with python-dbusmock, PyGObject, umockdev and
-- GStreamer's wavparse) run in test(), as Arch Linux's check() runs them.
-- GameMode (@main/gamemode, the game mode portal) and RealtimeKit
-- (@main/rtkit) are used over D-Bus when present (optional, as Arch Linux).

metadata({
	name = "xdg-desktop-portal",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Desktop integration portals for sandboxed apps",
	website = "https://flatpak.github.io/xdg-desktop-portal/",
	git = "https://github.com/flatpak/xdg-desktop-portal",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The xdg-desktop-portal contributors",
		website = "https://github.com/flatpak/xdg-desktop-portal",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "xdg-desktop-portal", pacman = "xdg-desktop-portal", apt = "xdg-desktop-portal" },
	},
	tags = { "c", "dbus", "desktop", "portal", "flatpak", "sandbox" },
	sources = {
		{
			url = "https://github.com/flatpak/xdg-desktop-portal/releases/download/"
				.. version
				.. "/xdg-desktop-portal-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
		{ path = "patches/0001-Allow-service-s-start-even-if-graphical-session-is-n.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bubblewrap",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libgudev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- rst2man, for the manual pages.
					"zoi:@core/python/docutils",
					"zoi:@core/systemd",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/geoclue:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/pipewire:dev",
					-- The test suite.
					"zoi:@core/python/pytest",
					"zoi:@core/umockdev:dev",
					"zoi:@main/gstreamer/gst-plugins-good",
					-- gdk-pixbuf's SVG loader: the tests' icons are SVG.
					"zoi:@main/librsvg",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/pygobject",
					"zoi:@main/python/python-dbusmock",
				},
			},
		},
	},
	runtime = {
		required = {
			-- bwrap, which sandboxes the image and sound validators.
			"zoi:@core/bubblewrap",
			"zoi:@core/fuse3",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/json-glib",
			"zoi:@core/libgudev",
			"zoi:@core/systemd",
			"zoi:@core/systemd:libs",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/geoclue",
			"zoi:@main/gstreamer/gst-plugins-base:libs",
			"zoi:@main/gstreamer",
			"zoi:@main/pipewire",
			"zoi:@main/pipewire:libs",
		},
		optional = {
			"zoi:@main/gamemode:for the game mode portal",
			"zoi:@main/rtkit:for the realtime portal",
			"zoi:@main/xdg-desktop-portal-gtk:a portal backend (GTK)",
		},
	},
})

local src = "xdg-desktop-portal-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i ../0001-Allow-service-s-start-even-if-graphical-session-is-n.patch
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dflatpak-interfaces=disabled",
			"-Ddocumentation=disabled",
			"-Dman-pages=enabled",
			"-Dgeoclue=enabled",
			"-Dgudev=enabled",
			"-Dsystemd=enabled",
			"-Dtests=enabled",
			"-Dinstalled-tests=false",
			"-Dsandboxed-image-validation=enabled",
			"-Dsandboxed-sound-validation=enabled",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, with the validators unsandboxed as Arch Linux runs
	-- them (bwrap cannot create namespaces inside the build sandbox), then
	-- the staged services.
	sh.run([[
		XDP_VALIDATE_ICON_INSECURE=1 XDP_VALIDATE_SOUND_INSECURE=1 \
			meson test -C build --print-errorlogs
		for p in xdg-desktop-portal xdg-document-portal xdg-permission-store \
			xdg-desktop-portal-validate-icon xdg-desktop-portal-validate-sound; do
			test -x "$ROOT/usr/lib/$p"
		done
		readelf -d "$ROOT/usr/lib/xdg-desktop-portal" | grep -q 'libpipewire-0.3'
		# It talks to GeoClue over D-Bus, with only constants of the library.
		grep -qaF 'org.freedesktop.GeoClue2.Location' "$ROOT/usr/lib/xdg-desktop-portal"
		grep -q '^Requires=dbus.service' "$ROOT/usr/lib/systemd/user/xdg-desktop-portal.service"
		test -f "$ROOT/usr/share/dbus-1/services/org.freedesktop.portal.Desktop.service"
		test -f "$ROOT/usr/share/dbus-1/interfaces/org.freedesktop.portal.FileChooser.xml"
		ls "$ROOT"/usr/share/man/man5/portals.conf.5* >/dev/null
		pkg-config --exists --print-errors --with-path="$ROOT/usr/share/pkgconfig" xdg-desktop-portal
	]])
	return true
end
