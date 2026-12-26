local version = ZOI.VERSION or "51.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). GNOME publishes no signature for it
-- (Arch Linux builds the git tag, unsigned).
local sha512 =
	"2932a8fac7a1be05e94f2327e28e489a8336d909cd3e915ddd2681c5fa813eb51d0cb9ce77b4ec6ff33a5ed32b50432b3b9306c561fdb64f822ff07b1dbb8afd"
local series = version:match("^(%d+)")

-- The shared GSettings schemas of the desktop (interface, fonts,
-- backgrounds, input sources, proxy, lockdown and the rest), as Arch Linux
-- builds and splits its pkgbase:
--   main:   the org.gnome.desktop.* schemas and the default fonts they
--           name (Adwaita Sans and Mono)
--   system: the org.gnome.system.* schemas (proxy, location, DNS-SD) and
--           the enums, for system services that need no desktop (Arch's
--           gsettings-system-schemas)
--   dev:    gdesktop-enums.h, its GIR and the pkg-config file (the
--           typelib stays in main)
-- The schemas are compiled by @core/glib2's glib-compile-schemas hook.

metadata({
	name = "gsettings-desktop-schemas",
	repo = "main",
	version = version,
	revision = "2",
	description = "GSettings schemas shared by the desktop components",
	website = "https://gitlab.gnome.org/GNOME/gsettings-desktop-schemas",
	git = "https://gitlab.gnome.org/GNOME/gsettings-desktop-schemas",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/gsettings-desktop-schemas",
	},
	sub_packages = { "main", "system", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		system = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		system = {},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "gsettings", "schemas", "desktop", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gsettings-desktop-schemas/"
					.. series
					.. "/gsettings-desktop-schemas-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gsettings-desktop-schemas/"
					.. series
					.. "/gsettings-desktop-schemas-"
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
					-- The GIR's placeholder library.
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/dconf",
					"zoi:@main/fonts/adwaita-fonts",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@main/dconf",
					"zoi:@main/fonts/adwaita-fonts",
					"zoi:@main/gsettings-desktop-schemas:system",
				},
			},
			system = {
				required = {
					"zoi:@main/dconf",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gsettings-desktop-schemas",
				},
			},
		},
	},
})

-- @core/glib2's global hook compiles all schemas after a transaction, but
-- --pure build environments run no global hooks: every program that starts an
-- HTTP session there (glib-networking's proxy module reads the system
-- schemas) aborted. They come with this package compiled.
local compile = [[
	if [ -x /usr/bin/glib-compile-schemas ]; then
		/usr/bin/glib-compile-schemas /usr/share/glib-2.0/schemas
	fi
]]

hooks({
	post_install = { compile },
	post_upgrade = { compile },
})

local src = "gsettings-desktop-schemas-" .. version
local system_files = {
	"usr/share/glib-2.0/schemas/org.gnome.desktop.enums.xml",
	"usr/share/glib-2.0/schemas/org.gnome.system.*.gschema.xml",
}
local dev_files = {
	"usr/include",
	"usr/share/gir-1.0",
	"usr/share/pkgconfig",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dintrospection=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(system_files)
		files.remove(dev_files)
	elseif sub == "system" then
		files.keep(system_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the schemas of main
		-- and system compile together (strictly) and name the Adwaita
		-- fonts.
		main = [[
			meson test -C build --print-errorlogs
			rm -rf schemas-all
			meson install -C build --no-rebuild --destdir "$PWD/schemas-all" >/dev/null
			glib-compile-schemas --strict "$PWD/schemas-all/usr/share/glib-2.0/schemas"
			test -s schemas-all/usr/share/glib-2.0/schemas/gschemas.compiled
			test ! -e "$ROOT/usr/share/glib-2.0/schemas/org.gnome.system.proxy.gschema.xml"
			grep -q 'Adwaita Sans' "$ROOT/usr/share/glib-2.0/schemas/org.gnome.desktop.interface.gschema.xml"
		]],
		system = [[
			test -f "$ROOT/usr/share/glib-2.0/schemas/org.gnome.desktop.enums.xml"
			test -f "$ROOT/usr/share/glib-2.0/schemas/org.gnome.system.proxy.gschema.xml"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gsettings-desktop-schemas/gdesktop-enums.h"
			test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion gsettings-desktop-schemas)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/GDesktopEnums-3.0.gir"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
