local version = ZOI.VERSION or "1.36.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the
-- git tag's commit, unsigned).
local sha512 =
	"081cb1f219b0ea44ff15b9ebb3696d976463530317244ce25b18cdc292d453fccd2619cc42ea07798604ed1e5f7c5295bcb7ba148f1ed3312bf8f80d8647e30a"
local series = version:match("^(%d+%.%d+)")

-- NetworkManager's system tray applet (nm-applet, for desktops with a
-- tray: Xfce, MATE, LXQt, window managers) and its GTK connection editor
-- (nm-connection-editor), built as Arch Linux builds them: mobile
-- broadband through ModemManager (mm-glib), the team editor (Jansson),
-- secrets through libsecret and @main/gnome/libnma's dialogs, the applet's
-- settings schema (which @main/gnome/libnma's certificate dialogs read)
-- and the manual pages; SELinux as Fedora. Upstream's
-- tests run in test().
-- Difference from Arch Linux: the AppIndicator (StatusNotifierItem) icon,
-- which Plasma and other Wayland trays show, comes from Ayatana's
-- @main/libayatana-appindicator (-Dappindicator=ayatana; Arch Linux links
-- Ubuntu's libappindicator-gtk3, which is not packaged), with the
-- XEmbed tray kept as the fallback; nm-applet --indicator selects it.
-- Split as Arch Linux's pkgbase (Arch's package names in brackets):
--   main:              the applet, its autostart entry and schema
--                      [network-manager-applet]
--   connection-editor: nm-connection-editor with its desktop entry,
--                      icons, metainfo, translations and manual page
--                      [nm-connection-editor]

metadata({
	name = "network-manager-applet",
	repo = "main/gnome",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Applet for managing network connections",
	website = "https://gitlab.gnome.org/GNOME/network-manager-applet",
	git = "https://gitlab.gnome.org/GNOME/network-manager-applet",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The NetworkManager contributors",
		website = "https://networkmanager.dev/",
	},
	sub_packages = { "main", "connection-editor" },
	main_subs = { "main" },
	sub_bins = {
		main = { "nm-applet" },
		["connection-editor"] = { "nm-connection-editor" },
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
			commands = { "nm-applet" },
			hints = { dnf = "network-manager-applet", pacman = "network-manager-applet", apt = "network-manager-applet" },
		},
		["connection-editor"] = {
			commands = { "nm-connection-editor" },
			hints = { dnf = "nm-connection-editor", pacman = "nm-connection-editor", apt = "network-manager-gnome" },
		},
	},
	tags = { "c", "gtk", "networkmanager", "network", "tray", "app" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/network-manager-applet/" .. series .. "/network-manager-applet-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/network-manager-applet/" .. series .. "/network-manager-applet-" .. version .. ".tar.xz",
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
					"zoi:@core/gobject-introspection",
					"zoi:@core/jansson",
					"zoi:@core/libsecret",
					"zoi:@core/libselinux",
					"zoi:@core/meson",
					"zoi:@core/modemmanager",
					"zoi:@core/modemmanager:libs",
					"zoi:@core/networkmanager",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/libnma:dev",
					"zoi:@main/libayatana-appindicator:dev",
					"zoi:@main/libdbusmenu:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsecret",
					"zoi:@core/libselinux",
					"zoi:@core/modemmanager:libs",
					"zoi:@core/networkmanager:libs",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libnma",
					"zoi:@main/gnome/libnma:gtk3",
					"zoi:@main/gnome/network-manager-applet:connection-editor",
					"zoi:@main/libayatana-appindicator",
					"zoi:@main/libdbusmenu",
					"zoi:@main/libdbusmenu:gtk3",
				},
			},
			["connection-editor"] = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/jansson",
					"zoi:@core/modemmanager:libs",
					"zoi:@core/networkmanager:libs",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libnma",
					"zoi:@main/gnome/libnma:gtk3",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@main/desktop-file-utils",
		},
	},
})

local src = "network-manager-applet-" .. version
-- What Arch Linux moves into nm-connection-editor.
local editor_files = {
	"usr/bin/nm-connection-editor",
	"usr/share/applications/nm-connection-editor.desktop",
	"usr/share/icons/hicolor/*/*/nm-device-wwan.*",
	"usr/share/icons/hicolor/*/*/nm-device-wwan-symbolic.*",
	"usr/share/locale",
	"usr/share/man/man1/nm-connection-editor.1*",
	"usr/share/metainfo",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dselinux=true", "-Dappindicator=ayatana" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(editor_files)
	elseif sub == "connection-editor" then
		files.keep(editor_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()); then the staged
		-- applet, its autostart entry and a valid settings schema.
		main = [[
			meson test -C build --print-errorlogs
			test -x "$ROOT/usr/bin/nm-applet"
			readelf -d "$ROOT/usr/bin/nm-applet" | grep -q 'libmm-glib'
			readelf -d "$ROOT/usr/bin/nm-applet" | grep -q 'libayatana-appindicator3'
			test -f "$ROOT/etc/xdg/autostart/nm-applet.desktop"
			s="$(mktemp -d "$PWD/schemas.XXXXXX")"
			cp "$ROOT/usr/share/glib-2.0/schemas/org.gnome.nm-applet.gschema.xml" "$s/"
			glib-compile-schemas --strict --targetdir="$s" "$s"
			test -s "$s/gschemas.compiled"
			rm -rf "$s"
			ls "$ROOT"/usr/share/man/man1/nm-applet.1* >/dev/null
		]],
		["connection-editor"] = [[
			test -x "$ROOT/usr/bin/nm-connection-editor"
			desktop-file-validate "$ROOT/usr/share/applications/nm-connection-editor.desktop"
			ls "$ROOT"/usr/share/locale/*/LC_MESSAGES/nm-applet.mo >/dev/null
		]],
	}
	sh.run(checks[sub])
	return true
end
