local version = ZOI.VERSION or "26.12.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the vala-panel-appmenu release tag (the module is a
-- subproject of it); hashed from a download: no distribution publishes
-- a hash of it. Arch Linux builds the same tag from git. Upstream signs
-- nothing.
local sha256 = "6b8ce5c5e1d0669290b6dae69ba66d44ef9c2aa0cec3f7088de56591c6a8d824"

-- The GTK module that exports GTK 3 applications' menus over D-Bus
-- (com.canonical.dbusmenu), so Plasma's global menu (@main/kde/plasma-
-- workspace) and other desktops' menu bars show them, as Arch Linux builds
-- it from vala-panel-appmenu's subprojects: appmenu-glib-translator first
-- (with its GObject introspection data and Vala bindings), then the module
-- for GTK 3 with Wayland support against it, and Arch Linux's systemd
-- user environment generator (files/80-appmenu-gtk-module.sh), which adds
-- the module to GTK_MODULES. Split:
--   main: the module, the libraries, typelib, the default settings (in
--         /etc/xdg), the systemd user unit and the environment generator
--   dev:  headers, .so links, pkg-config files, GIR and Vala bindings

metadata({
	name = "appmenu-gtk-module",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Application Menu GTK Module",
	website = "https://gitlab.com/vala-panel-project/vala-panel-appmenu",
	git = "https://gitlab.com/vala-panel-project/vala-panel-appmenu",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Konstantin Pugin and the vala-panel-appmenu contributors",
		website = "https://gitlab.com/vala-panel-project/vala-panel-appmenu",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/xdg/appmenu-gtk-module/default.conf" },
	},
	sub_provides = {
		main = { "libappmenu-glib-translator.so", "libappmenu-gtk3-parser.so" },
		dev = {},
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
			hints = { pacman = "appmenu-gtk-module", apt = "appmenu-gtk3-module" },
		},
	},
	tags = { "c", "gtk", "dbus", "desktop", "global-menu" },
	sources = {
		{
			url = "https://gitlab.com/vala-panel-project/vala-panel-appmenu/-/archive/"
				.. version
				.. "/vala-panel-appmenu-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/glib2:dev",
					"zoi:@core/gobject-introspection",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- The systemd user unit (its directory, from systemd.pc).
					"zoi:@core/systemd",
					"zoi:@core/vala",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk3:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/wayland",
					"zoi:@main/at-spi2-core",
					"zoi:@main/cairo",
					"zoi:@main/dconf",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk3",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:dev",
					"zoi:@main/appmenu-gtk-module",
				},
			},
		},
	},
})

local src = "vala-panel-appmenu-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libappmenu-glib-translator.so",
	"usr/lib/libappmenu-gtk3-parser.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

--- Configures, builds and (in package()) installs one Meson subproject,
--- with arch-meson's defaults (as lua-utils/meson.lua) and `env`.
local function meson_build(subproject, build, flags, env)
	env.SRC = src .. "/subprojects/" .. subproject
	env.BUILD = build
	env.FLAGS = flags
	sh.run(
		[[
		if [ -z "${ROOT:-}" ]; then
			meson setup "$SRC" "$BUILD" --prefix=/usr --libdir=lib --libexecdir=lib \
				--sbindir=bin --buildtype=plain --auto-features=enabled \
				--wrap-mode=nodownload -Db_pie=true $FLAGS
			meson compile -C "$BUILD" -j"$(nproc)"
		else
			meson install -C "$BUILD" --destdir "$ROOT"
		fi
	]],
		env
	)
end

function build()
	once.run("built", function()
		meson_build("appmenu-glib-translator", "build-translator", "", {})
		-- As Arch Linux: the module builds against the translator's
		-- uninstalled library.
		sh.run(
			[[
			export PKG_CONFIG_PATH="$PWD/build-translator/meson-private${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
			export CFLAGS="${CFLAGS:-} -I$PWD/$SRC/subprojects/appmenu-glib-translator/exporter"
			export LDFLAGS="${LDFLAGS:-} -L$PWD/build-translator"
			meson setup "$SRC/subprojects/appmenu-gtk-module" build --prefix=/usr --libdir=lib \
				--libexecdir=lib --sbindir=bin --buildtype=plain --auto-features=enabled \
				--wrap-mode=nodownload -Db_pie=true -Dgtk=3
			meson compile -C build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson_build("appmenu-glib-translator", "build-translator", "", {})
	sh.run([[meson install -C build --destdir "$ROOT"]])
	sh.run([[install -Dm755 "$PKGLUADIR/files/80-appmenu-gtk-module.sh" -t "$ROOT/usr/lib/systemd/user-environment-generators"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/subprojects/appmenu-gtk-module/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged module links GTK 3 and the translator, and the
		-- environment generator adds it to GTK_MODULES once.
		main = [[
			mod="$ROOT/usr/lib/gtk-3.0/modules/libappmenu-gtk-module.so"
			readelf -d "$mod" | grep -q 'libgtk-3\.so\.0'
			readelf -d "$(ls "$ROOT"/usr/lib/libappmenu-glib-translator.so.0* | head -1)" | grep -q 'SONAME.*libappmenu-glib-translator\.so\.0'
			test -f "$ROOT/etc/xdg/appmenu-gtk-module/default.conf"
			test -f "$ROOT/usr/lib/systemd/user/appmenu-gtk-module.service"
			gen="$ROOT/usr/lib/systemd/user-environment-generators/80-appmenu-gtk-module.sh"
			test "$(env -u GTK_MODULES UBUNTU_MENUPROXY=1 "$gen")" = "GTK_MODULES=appmenu-gtk-module"
			test "$(GTK_MODULES=foo UBUNTU_MENUPROXY=1 "$gen")" = "GTK_MODULES=foo:appmenu-gtk-module"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists appmenu-glib-translator
			ls "$ROOT"/usr/share/gir-1.0/*.gir >/dev/null
			ls "$ROOT"/usr/share/vala/vapi/appmenu-glib-translator.vapi >/dev/null
		]],
	}
	sh.run(checks[sub])
	return true
end
