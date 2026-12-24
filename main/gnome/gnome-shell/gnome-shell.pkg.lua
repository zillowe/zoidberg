local version = ZOI.VERSION or "51.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball, which carries the subprojects Arch Linux takes
-- from git (libgnome-volume-control, libshew and jasmine-gjs); the hash
-- matches Fedora's sources file (sha512). GNOME publishes no signature for
-- it (Arch builds the git tag, unsigned).
local sha512 = "a8e2645a31dc6439452c36f5797d30ddb99e7dd41e9c22ec7bd791bba7943710634865cb146f88570a8e2f52ed64c912feeb060f5165e058d0016b9417f5600e"
local major = version:match("^(%d+)")

-- The GNOME desktop shell, as Arch Linux builds it: the shell on top of
-- mutter (JavaScript through gjs), its St toolkit and Shell libraries with
-- their introspection data, the calendar server (evolution-data-server),
-- the network agent and portal helper (NetworkManager, libnma, WebKitGTK
-- for captive portals), the polkit and keyring prompts, the Bluetooth,
-- volume (gvc, PipeWire's pulse server), camera monitor (PipeWire),
-- weather and location, screen recording, the IBus input method support,
-- the login screen mode (libgdm), the gnome-extensions tool with its bash
-- completion, the systemd user units, the manual pages (docutils) and the
-- API reference (gi-docgen); built with Arch Linux's flags (-O3,
-- -fno-semantic-interposition, -Bsymbolic-functions). Upstream's tests
-- need a running compositor: -Dtests=false, as Arch. The keyboard
-- shortcut descriptions go to gnome-control-center's keybindings directory
-- (its default without gnome-keybindings.pc, so no build dependency on
-- gnome-control-center, whose keybindings sub-package Arch uses).
-- Split as Arch Linux's pkgbase:
--   main: the shell, its libraries, data, units and translations
--   docs: the API reference (Arch's gnome-shell-docs)

metadata({
	name = "gnome-shell",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Next generation desktop shell",
	website = "https://gitlab.gnome.org/GNOME/gnome-shell",
	git = "https://gitlab.gnome.org/GNOME/gnome-shell",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gnome-shell",
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gnome-shell", "gnome-extensions", "gnome-shell-extension-tool", "gnome-shell-test-tool" },
		docs = {},
	},
	sub_provides = {
		main = {},
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "gnome-shell", "gnome-extensions" },
			hints = { dnf = "gnome-shell", pacman = "gnome-shell", apt = "gnome-shell" },
		},
	},
	tags = { "c", "javascript", "gnome", "desktop", "shell", "wayland" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-shell/"
					.. major
					.. "/gnome-shell-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-shell/"
					.. major
					.. "/gnome-shell-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/bash-completion",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@core/meson",
					"zoi:@core/networkmanager",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					-- rst2man, the manual pages.
					"zoi:@core/python/docutils",
					"zoi:@core/systemd",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@main/at-spi2-core:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/glycin:dev",
					"zoi:@main/gnome/evolution-data-server:dev",
					"zoi:@main/gnome/gcr-4:dev",
					"zoi:@main/gnome/gjs",
					"zoi:@main/gnome/gjs:dev",
					-- The gnome-extensions tool packs archives with it.
					"zoi:@main/gnome/gnome-autoar:dev",
					"zoi:@main/gnome/gnome-desktop:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/mutter:dev",
					"zoi:@main/graphene:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/librsvg:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/pipewire:dev",
					"zoi:@main/sassc",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gobject-introspection:runtime",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/json-glib",
					"zoi:@core/libcanberra",
					"zoi:@core/libical",
					"zoi:@core/libsecret",
					"zoi:@core/libxml2",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/polkit",
					"zoi:@core/pulseaudio:glib2",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/systemd:libs",
					"zoi:@core/unzip",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxfixes",
					"zoi:@main/accountsservice",
					"zoi:@main/at-spi2-core",
					"zoi:@main/cairo",
					"zoi:@main/dconf",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/glycin",
					"zoi:@main/gnome/gcr-4",
					"zoi:@main/gnome/gdm:libgdm",
					"zoi:@main/gnome/gjs",
					"zoi:@main/gnome/gnome-autoar",
					"zoi:@main/gnome/gnome-desktop",
					"zoi:@main/gnome/gnome-session",
					"zoi:@main/gnome/gnome-settings-daemon",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/gnome/libgweather-4",
					"zoi:@main/gnome/libnma:gtk4",
					"zoi:@main/gnome/mutter",
					"zoi:@main/gnome/webkitgtk",
					"zoi:@main/graphene",
					"zoi:@main/gsettings-desktop-schemas",
					"zoi:@main/ibus",
					"zoi:@main/ibus:libibus",
					"zoi:@main/libglvnd",
					"zoi:@main/librsvg",
					"zoi:@main/libsoup3",
					"zoi:@main/pango",
					"zoi:@main/pipewire",
					"zoi:@main/upower",
				},
				optional = {
					"zoi:@main/gnome/evolution-data-server",
					"zoi:@main/gnome/gnome-bluetooth-3.0",
					"zoi:@main/gnome/gnome-control-center",
					"zoi:@main/gstreamer/gst-plugins-good",
					"zoi:@main/malcontent:libmalcontent:parental controls",
					"zoi:@main/power-profiles-daemon",
					"zoi:@main/python/pygobject",
					"zoi:@main/switcheroo-control",
				},
			},
			docs = {},
		},
	},
})

local src = "gnome-shell-" .. version
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		-- Arch Linux's flags for the shell (the later -O3 wins).
		sh.run([[export CFLAGS="${CFLAGS:-} -O3 -fno-semantic-interposition"
			export LDFLAGS="${LDFLAGS:-} -Wl,-Bsymbolic-functions"
			meson setup "$SRC" build \
				--prefix=/usr --libdir=lib --libexecdir=lib --sbindir=bin \
				--buildtype=plain --auto-features=enabled --wrap-mode=nodownload \
				-Db_pie=true \
				-Dgtk_doc=true \
				-Dtests=false
		]], { SRC = src })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(docs_files)
	else
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The shell needs a running compositor (Arch Linux runs no
		-- tests either): the staged shell, its libraries and typelibs,
		-- the helpers, units and the extensions tool.
		main = [[
			test -x "$ROOT/usr/bin/gnome-shell"
			test -x "$ROOT/usr/bin/gnome-extensions"
			for l in shell st; do
				test -e "$ROOT/usr/lib/gnome-shell/lib$l-$MAJOR.so"
			done
			for t in Shell St Gvc; do
				ls "$ROOT"/usr/lib/gnome-shell/$t-*.typelib >/dev/null
			done
			for h in gnome-shell-calendar-server gnome-shell-perf-helper \
				gnome-shell-portal-helper; do
				test -x "$ROOT/usr/lib/$h"
			done
			readelf -d "$ROOT/usr/bin/gnome-shell" | grep -q "libmutter-$MAJOR.so"
			test -f "$ROOT/usr/lib/systemd/user/org.gnome.Shell@.service"
			test -f "$ROOT/usr/share/glib-2.0/schemas/org.gnome.shell.gschema.xml"
			ls "$ROOT"/usr/share/man/man1/gnome-extensions.1* >/dev/null
			ls "$ROOT"/usr/share/gnome-control-center/keybindings/*.xml >/dev/null
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { VER = version, MAJOR = major })
	return true
end
