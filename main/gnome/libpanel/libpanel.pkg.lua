local version = ZOI.VERSION or "1.10.4"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME GitLab's archive of the tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream publishes no signature (Arch Linux builds
-- the git tag).
local sha512 =
	"14613395f9c744ba362b83a6d859bda660daf1d2a8d89fa15cbf79440cb8bee768a32287128aa387c719a6ee5e43741e5f826fa57bccc3d0f37c242dc340fcb6"

-- Dock and panel widgets for GTK 4 and libadwaita applications (Sysprof,
-- GNOME Builder, Text Pieces). Built as Arch Linux builds it: with the
-- example application (-Dinstall-examples=true), introspection data, the
-- Vala API and the API reference (gi-docgen); upstream's tests run in
-- test() as Arch runs them.
-- Split as Arch Linux's pkgbase:
--   main: the library, its typelib, icons, translations and the example
--         [libpanel]
--   dev:  headers, .so link, pkg-config file, GIR and vapi
--   docs: the API reference [libpanel-docs]

metadata({
	name = "libpanel",
	repo = "main/gnome",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Dock and panel library for GTK 4",
	website = "https://gitlab.gnome.org/GNOME/libpanel",
	git = "https://gitlab.gnome.org/GNOME/libpanel",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christian Hergert and the libpanel contributors",
		website = "https://gitlab.gnome.org/GNOME/libpanel",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "libpanel-example" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libpanel-1.so" },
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
			libs = { "libpanel-1.so.1" },
			hints = { dnf = "libpanel", pacman = "libpanel", apt = "libpanel-1-1" },
		},
	},
	tags = { "c", "library", "gtk", "gnome", "widgets" },
	sources = {
		{
			url = "https://gitlab.gnome.org/GNOME/libpanel/-/archive/" .. version .. "/libpanel-" .. version .. ".tar.gz",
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
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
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
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/cairo",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/gnome/libadwaita",
					"zoi:@main/graphene",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libadwaita:dev",
					"zoi:@main/gnome/libpanel",
				},
			},
			docs = {},
		},
	},
})

local src = "libpanel-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libpanel-1.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dinstall-examples=true", "-Ddocs=enabled" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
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
		-- Upstream's tests, as Arch Linux runs them; then the staged
		-- library, typelib and example.
		main = [[
			meson test -C build --print-errorlogs
			lib="$(ls "$ROOT"/usr/lib/libpanel-1.so.? | head -n1)"
			readelf -d "$lib" | grep -q 'libadwaita-1'
			nm -D "$lib" | grep -q ' T panel_init'
			test -s "$ROOT/usr/lib/girepository-1.0/Panel-1.typelib"
			test -x "$ROOT/usr/bin/libpanel-example"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libpanel-1/libpanel.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libpanel-1)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Panel-1.gir"
			test -s "$ROOT/usr/share/vala/vapi/libpanel-1.vapi"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/panel-1.0/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
