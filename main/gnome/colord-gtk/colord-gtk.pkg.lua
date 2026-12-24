local version = ZOI.VERSION or "0.3.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file (sha512).
local sha512 = "d8ac4e6f32a0672cd4e87585a03e82ecfc359ae4b99a4a6529ad81025f9beec5a3b479e94dff9a7e49db03e99671099b7f8370f6f87791e5a9fc008da859b238"
-- No signature check for 0.3.1 only: its signature is good by GnuPG, made
-- 2024-01-25 with 163EB50119225DB3DF8F49EA17ACBA8DFA970E17 (Richard Hughes,
-- listed by Arch Linux), but Zoi's verifier refuses the key, whose
-- self-signatures at that time were SHA-1. The pinned hash is the trust anchor.
-- The key has a newer self-signature since 2024-04-17: the next upstream
-- release brings the check back (sig, keys and the key file).

-- GTK integration for colord (colour-managed widgets and the colord
-- sensor/profile helpers), as Arch Linux builds its colord-gtk pkgbase:
-- libcolord-gtk4 (GNOME Settings' Color panel), libcolord-gtk for GTK 3
-- (GNOME Color Manager) with its introspection data, the Vala API and the
-- cd-convert tool, the API reference (gtk-doc) and the manual page.
-- Upstream's tests need a running colord and a display and are not run;
-- test() checks the staged files.
-- Split as Arch Linux's pkgbase (Arch's package names in brackets):
--   main: libcolord-gtk4 [colord-gtk4]
--   gtk3: libcolord-gtk, its typelib and cd-convert [colord-gtk]
--   dev:  headers, .so links, pkg-config files, GIR and vapi (Arch's
--         colord-gtk-common, with the other split packages)
--   docs: the API reference

metadata({
	name = "colord-gtk",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GTK integration for libcolord",
	website = "https://www.freedesktop.org/software/colord/",
	git = "https://github.com/hughsie/colord-gtk",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes",
		website = "https://github.com/hughsie/colord-gtk",
	},
	sub_packages = { "main", "gtk3", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gtk3 = { "cd-convert" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libcolord-gtk4.so" },
		gtk3 = { "libcolord-gtk.so" },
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
			libs = { "libcolord-gtk4.so.1" },
			hints = { dnf = "colord-gtk4", pacman = "colord-gtk4", apt = "libcolord-gtk4-1t64" },
		},
		gtk3 = {
			commands = { "cd-convert" },
			libs = { "libcolord-gtk.so.1" },
			hints = { dnf = "colord-gtk", pacman = "colord-gtk", apt = "libcolord-gtk1" },
		},
	},
	tags = { "c", "library", "color", "gtk", "colord" },
	sources = {
		{
			url = "https://www.freedesktop.org/software/colord/releases/colord-gtk-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/docbook/utils",
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/cairo:dev",
					"zoi:@main/colord:dev",
					"zoi:@main/gnome/gtk3:dev",
					"zoi:@main/gnome/gtk4:dev",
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
					"zoi:@main/cairo",
					"zoi:@main/colord:libs",
					"zoi:@main/gnome/gtk4",
				},
			},
			gtk3 = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/cairo",
					"zoi:@main/colord:libs",
					"zoi:@main/gnome/gtk3",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/colord:dev",
					"zoi:@main/gnome/colord-gtk",
					"zoi:@main/gnome/colord-gtk:gtk3",
				},
			},
			docs = {},
		},
	},
})

local src = "colord-gtk-" .. version
local gtk3_files = {
	"usr/bin/cd-convert",
	"usr/lib/libcolord-gtk.so.*",
	"usr/lib/girepository-1.0",
	"usr/share/man/man1/cd-convert.1*",
}
local dev_files = {
	"usr/include",
	"usr/lib/libcolord-gtk.so",
	"usr/lib/libcolord-gtk4.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dvapi=true", "-Dtests=false" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(gtk3_files)
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "gtk3" then
		files.keep(gtk3_files)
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
		main = [[
			test -e "$ROOT/usr/lib/libcolord-gtk4.so.1"
			readelf -d "$ROOT/usr/lib/libcolord-gtk4.so.1" | grep -q 'libgtk-4'
		]],
		gtk3 = [[
			test -x "$ROOT/usr/bin/cd-convert"
			test -e "$ROOT/usr/lib/libcolord-gtk.so.1"
			test -s "$ROOT/usr/lib/girepository-1.0/ColordGtk-1.0.typelib"
		]],
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion colord-gtk4)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion colord-gtk)" = "$VER"
			ls "$ROOT"/usr/share/vala/vapi/colord-gtk.vapi >/dev/null
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
