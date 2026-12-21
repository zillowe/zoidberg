local version = ZOI.VERSION or "1.10.6"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the
-- git tag's commit, unsigned).
local sha512 = "4801db35a8d510c651fc91da4f394a665a4ba5c35fbefe0496363c404b49d5f4e103f49084220ee58b995684d2ac93643320b7d1777ebeea555e7657768a1f6a"
local series = version:match("^(%d+%.%d+)")

-- NetworkManager's GUI library (the Wi-Fi, VPN and 802.1X secret dialogs,
-- the mobile broadband wizard with mobile-broadband-provider-info, the
-- certificate chooser through GCR 4), as Arch Linux builds its libnma
-- pkgbase: libnma for GTK 3 and libnma-gtk4 (-Dlibnma_gtk4=true; GNOME
-- Shell, GNOME Settings and GNOME Initial Setup use it), with their
-- introspection data, the Vala APIs and the API reference (gtk-doc). As
-- Arch, nm-applet's settings schema (the certificate dialogs' "ignore CA
-- certificate" keys) is left to nm-applet, which installs it:
-- @main/gnome/network-manager-applet, an optional dependency.
-- Upstream's tests run in test().
-- Split as Arch Linux's pkgbase (Arch's package names in brackets):
--   main: the shared data and translations [libnma-common]
--   gtk3: libnma and its typelib [libnma]
--   gtk4: libnma-gtk4 and its typelib [libnma-gtk4]
--   dev:  headers, .so links, pkg-config files, GIRs and vapis of both
--   docs: the API reference [libnma-docs]

metadata({
	name = "libnma",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "NetworkManager GUI client library",
	website = "https://gitlab.gnome.org/GNOME/libnma",
	git = "https://gitlab.gnome.org/GNOME/libnma",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The NetworkManager contributors",
		website = "https://networkmanager.dev/",
	},
	sub_packages = { "main", "gtk3", "gtk4", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gtk3 = {},
		gtk4 = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = {},
		gtk3 = { "libnma.so" },
		gtk4 = { "libnma-gtk4.so" },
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
		gtk3 = {
			libs = { "libnma.so.0" },
			hints = { dnf = "libnma", pacman = "libnma", apt = "libnma0" },
		},
		gtk4 = {
			libs = { "libnma-gtk4.so.0" },
			hints = { dnf = "libnma-gtk4", pacman = "libnma-gtk4", apt = "libnma-gtk4-0" },
		},
	},
	tags = { "c", "library", "networkmanager", "gtk", "network" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libnma/" .. series .. "/libnma-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libnma/" .. series .. "/libnma-" .. version .. ".tar.xz",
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
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/meson",
					"zoi:@core/mobile-broadband-provider-info",
					"zoi:@core/networkmanager",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gnome/gcr-4:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/iso-codes",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/mobile-broadband-provider-info",
					"zoi:@core/networkmanager:libs",
					"zoi:@main/dconf",
					"zoi:@main/gnome/gcr-4",
					"zoi:@main/iso-codes",
				},
				optional = {
					"zoi:@main/gnome/network-manager-applet:for the settings schema of the certificate dialogs",
				},
			},
			gtk3 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/networkmanager:libs",
					"zoi:@main/gnome/gcr-4",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/libnma",
				},
			},
			gtk4 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/networkmanager:libs",
					"zoi:@main/gnome/gcr-4",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libnma",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libnma:gtk3",
					"zoi:@main/gnome/libnma:gtk4",
				},
			},
			docs = {},
		},
	},
})

local src = "libnma-" .. version
local gtk3_files = {
	"usr/lib/libnma.so.*",
	"usr/lib/girepository-1.0/NMA-*",
}
local gtk4_files = {
	"usr/lib/libnma-gtk4.so.*",
	"usr/lib/girepository-1.0/NMA4-*",
}
local dev_files = {
	"usr/include",
	"usr/lib/libnma.so",
	"usr/lib/libnma-gtk4.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dlibnma_gtk4=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	-- As Arch Linux: nm-applet's schema belongs to nm-applet.
	sh.run([[rm -f "$ROOT/usr/share/glib-2.0/schemas/org.gnome.nm-applet.gschema.xml"]])
	if sub == "main" then
		files.remove(gtk3_files)
		files.remove(gtk4_files)
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "gtk3" then
		files.keep(gtk3_files)
	elseif sub == "gtk4" then
		files.keep(gtk4_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged data.
		main = [[
			meson test -C build --print-errorlogs
			ls "$ROOT"/usr/share/locale/*/LC_MESSAGES/libnma.mo >/dev/null
		]],
		gtk3 = [[
			test -e "$ROOT/usr/lib/libnma.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/NMA-1.0.typelib"
			readelf -d "$ROOT/usr/lib/libnma.so.0" | grep -q 'libgtk-3'
		]],
		gtk4 = [[
			test -e "$ROOT/usr/lib/libnma-gtk4.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/NMA4-1.0.typelib"
			readelf -d "$ROOT/usr/lib/libnma-gtk4.so.0" | grep -q 'libgtk-4'
		]],
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libnma)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libnma-gtk4)" = "$VER"
			ls "$ROOT"/usr/share/vala/vapi/libnma-gtk4.vapi >/dev/null
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
