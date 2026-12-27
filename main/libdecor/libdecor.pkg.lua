local version = ZOI.VERSION or "0.2.5"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The archive upstream uploads with each release (its .sha256sum and Fedora's
-- sources file agree with the hash). Not GitLab's archive of the tag: that
-- address answers with a gzip or a bzip2 file, whichever it made first.
local sha512 =
	"fb74c047ba6fb53cb892c0fb19b4dfdfe0fe33746392f624e179f874e23e6e52e893909544ed7751680c522fb34926fd79765a61e119db0678f02d8ae3bdea74"
local archive = "libdecor-" .. version .. ".tar.xz"

-- As Arch Linux: libdecor with its Cairo plugin (Pango titles, the cursor
-- settings read over D-Bus) and its GTK 3 plugin, without the demo. Arch
-- Linux ships both plugins in one package with GTK 3 optional; here the
-- GTK plugin is the gtk sub-package, so programs using libdecor (SDL,
-- mpv, mesa-utils) do not pull in GTK.

-- First build: while true, the build goes without @main/gnome/gtk3 (no
-- GTK plugin, -Dgtk=disabled: the gtk sub-package ships only the licence;
-- the Cairo plugin is built as always). GTK 3 needs this package through
-- its dependencies, a cycle among packages never published before.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

local gtk_files = { "usr/lib/libdecor/plugins-1/libdecor-gtk.so" }

metadata({
	name = "libdecor",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Client-side decorations library for Wayland clients",
	website = "https://gitlab.freedesktop.org/libdecor/libdecor",
	git = "https://gitlab.freedesktop.org/libdecor/libdecor",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jonas Ådahl and the libdecor contributors",
		website = "https://gitlab.freedesktop.org/libdecor/libdecor",
	},
	sub_packages = { "main", "gtk" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		gtk = {},
	},
	sub_provides = {
		main = { "libdecor-0.so" },
		gtk = {},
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
			libs = { "libdecor-0.so.0" },
			hints = { dnf = "libdecor", pacman = "libdecor", apt = "libdecor-0-0" },
		},
	},
	tags = { "c", "library", "wayland", "decorations", "gui" },
	sources = {
		{
			url = {
				"https://gitlab.freedesktop.org/libdecor/libdecor/-/releases/" .. version .. "/downloads/" .. archive,
				"https://src.fedoraproject.org/repo/pkgs/libdecor/" .. archive .. "/sha512/" .. sha512 .. "/" .. archive,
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
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@main/cairo:dev",
					"zoi:@main/pango:dev",
					full_build_only("zoi:@main/gnome/gtk3:dev"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/glibc",
					"zoi:@core/wayland",
					"zoi:@main/cairo",
					"zoi:@main/pango",
				},
				optional = {
					"zoi:@main/libdecor:gtk: decorations drawn by GTK 3",
				},
			},
			gtk = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/wayland",
					"zoi:@main/cairo",
					"zoi:@main/libdecor",
					full_build_only("zoi:@main/gnome/gtk3"),
				},
			},
		},
	},
})

local src = "libdecor-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddemo=false",
			"-Ddbus=enabled",
			first_build and "-Dgtk=disabled" or "-Dgtk=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	-- The first build has no GTK plugin: main has nothing to remove, and
	-- gtk keeps nothing but the licence.
	if sub == "main" then
		files.remove(first_build and {} or gtk_files)
	elseif sub == "gtk" then
		files.keep(first_build and {} or gtk_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged library and Cairo plugin.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libdecor-0.so.0"
			nm -D --defined-only "$ROOT/usr/lib/libdecor/plugins-1/libdecor-cairo.so" | grep -q ' libdecor_plugin_description$'
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libdecor-0)" = "$VER"
		]],
		gtk = [[
			if [ "$FIRST_BUILD" = 0 ]; then
				nm -D --defined-only "$ROOT/usr/lib/libdecor/plugins-1/libdecor-gtk.so" | grep -q ' libdecor_plugin_description$'
				readelf -d "$ROOT/usr/lib/libdecor/plugins-1/libdecor-gtk.so" | grep -q 'libgtk-3.so'
			else
				test ! -e "$ROOT/usr/lib/libdecor/plugins-1/libdecor-gtk.so"
			fi
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], {
			VER = version,
			FIRST_BUILD = first_build and "1" or "0",
		})
	end
	return true
end
