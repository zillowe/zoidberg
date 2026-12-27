local version = ZOI.VERSION or "51.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball, which carries the gnome-pwa-list subproject Arch
-- Linux takes from git; the hash matches Fedora's sources file (sha512).
-- Arch checks the git tag's signature; the tarball itself is not signed.
local sha512 = "3fc983c3ec0620e067d04ec89f85dd56953b1d9e3e48d747e568be9f70712b8f0ef88d7481e072b061ce1aff790ad7191f147806097fb0fe2b98b159a7e9413b"
local major = version:match("^(%d+)")

-- GNOME Software, as Arch Linux builds it but with the PackageKit plugin on:
-- the GTK 4 and libadwaita app store with its AppStream catalog (libxmlb,
-- GNOME's recommendations from gnome-app-list), the Flatpak plugin
-- (Flathub and the other remotes, through libflatpak and OSTree), the fwupd
-- plugin (firmware updates), the malcontent plugin (parental controls on
-- app ratings), web apps (gnome-pwa-list), the polkit, GUdev and Sysprof
-- integration, the plugin API reference (gtk-doc) and the manual page.
-- The PackageKit plugin (-Dpackagekit=true; Arch Linux turns it off) talks
-- to the org.freedesktop.PackageKit D-Bus service through
-- libpackagekit-glib: on ZoiOS that service is Zoi's daemon zoid, so system
-- packages and updates show up and install through Zoi. Upstream's tests
-- run in test(); the ones needing a display or a session bus are skipped by
-- upstream when neither is there.
-- Split as Arch Linux's gnome-software, with the plugin API apart:
--   main: GNOME Software, its plugins, data and translations
--   dev:  the plugin headers and pkg-config file (Arch keeps them)
--   docs: the plugin API reference

metadata({
	name = "gnome-software",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GNOME Software Tools",
	website = "https://apps.gnome.org/Software/",
	git = "https://gitlab.gnome.org/GNOME/gnome-software",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes, Milan Crha, Philip Withnall and the GNOME Software contributors",
		website = "https://gitlab.gnome.org/GNOME/gnome-software",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gnome-software" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = {},
		dev = {},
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
			commands = { "gnome-software" },
			hints = { dnf = "gnome-software", pacman = "gnome-software", apt = "gnome-software" },
		},
	},
	tags = { "c", "gnome", "app-store", "flatpak", "packagekit" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gnome-software/"
					.. major
					.. "/gnome-software-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gnome-software/"
					.. major
					.. "/gnome-software-"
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
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gtk-doc",
					"zoi:@core/itstool",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libgudev",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@main/appstream:dev",
					"zoi:@main/flatpak:dev",
					"zoi:@main/fwupd:dev",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/libglib-testing:dev",
					"zoi:@main/libpackagekit-glib:dev",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/libxmlb:dev",
					"zoi:@main/malcontent:dev",
					"zoi:@main/ostree:dev",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/json-glib",
					"zoi:@core/libgudev",
					"zoi:@core/polkit",
					"zoi:@core/systemd",
					"zoi:@main/appstream",
					"zoi:@main/dconf",
					"zoi:@main/flatpak",
					"zoi:@main/fwupd",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gnome-app-list",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/gsettings-desktop-schemas",
					"zoi:@main/libpackagekit-glib",
					"zoi:@main/libsoup3",
					"zoi:@main/libxmlb",
					"zoi:@main/malcontent:libmalcontent",
					"zoi:@main/ostree",
					"zoi:@main/pango",
				},
				optional = {
					-- The PackageKit service the plugin talks to (zoid).
					"zoi:@core/zoi",
					"zoi:@main/malcontent",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/appstream:dev",
					"zoi:@main/gnome/gnome-software",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/libxmlb:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "gnome-software-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/pkgconfig",
}
local docs_files = { "usr/share/gtk-doc" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# A plugin that queued a reload while it was shut down aborted the
			# program (and the flatpak test, by chance).
			patch -Np1 -i "$PKGLUADIR/patches/0001-gs-plugin-Clear-pending-signals-after-shutdown.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dpackagekit=true",
			"-Dflatpak=true",
			"-Dfwupd=true",
			"-Dmalcontent=true",
			"-Dgtk_doc=true",
			"-Dsysprof=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
		-- It tells about updates; downloading and installing them is the
		-- user's choice (Preferences > Automatic Updates).
		sh.run([[
			install -Dm644 "$PKGLUADIR/files/20-parlex-gnome-software.gschema.override" \
				"$ROOT/usr/share/glib-2.0/schemas/20-parlex-gnome-software.gschema.override"
		]])
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests on a private session bus, then the staged
		-- program and its plugins.
		main = [[
			# The tests read the system's schemas and MIME database, which
			# install hooks make; hooks do not run here.
			glib-compile-schemas /usr/share/glib-2.0/schemas
			PKGSYSTEM_ENABLE_FSYNC=0 update-mime-database /usr/share/mime
			# Every plugin test connects to the system bus, so the private bus
			# stands in for it. As upstream's CI: no packagekit and fwupd
			# tests, which need those daemons, and no Flatpak triggers.
			mkdir -p no-triggers
			FLATPAK_TRIGGERSDIR="$PWD/no-triggers" dbus-run-session -- sh -c '
				DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS" exec \
					meson test -C build --print-errorlogs --timeout-multiplier 4 \
					--no-suite flaky --no-suite packagekit --no-suite fwupd'
			test -x "$ROOT/usr/bin/gnome-software"
			# The override names a real setting.
			s="$ROOT/usr/share/glib-2.0/schemas"
			grep -q 'name="download-updates"' "$s/org.gnome.software.gschema.xml"
			for p in packagekit flatpak fwupd malcontent; do
				ls "$ROOT"/usr/lib/gnome-software/plugins-*/libgs_plugin_$p.so >/dev/null
			done
			ls "$ROOT"/usr/lib/gnome-software/libgnomesoftware.so* >/dev/null
			test -f "$ROOT/usr/share/applications/org.gnome.Software.desktop"
			ls "$ROOT"/usr/share/man/man1/gnome-software.1* >/dev/null
		]],
		dev = [[
			ls "$ROOT"/usr/include/gnome-software/gnome-software.h >/dev/null
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gnome-software)" = "$VER"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
