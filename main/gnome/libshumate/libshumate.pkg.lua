local version = ZOI.VERSION or "1.7.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the signed git tag, which needs a checkout).
local sha512 =
	"212a9687d86e6223eb0e81308011f10fe5e726a065a7d9f90738de0bb65f5901479807e94b3791f22edcc7754a01a7a2013132cc56ea74d36359d6f91bc84371"
local series = version:match("^(%d+%.%d+)")

-- The GTK 4 map widget of GNOME Maps, Weather, Clocks and Photos, built as
-- Arch Linux's libshumate: raster and vector tiles (the vector renderer
-- decodes Mapbox Vector Tiles with protobuf-c), the tile cache in SQLite,
-- downloads with libsoup 3, sysprof marks, the shumate-demo program,
-- introspection data, the Vala API and the API reference (gi-docgen).
-- Upstream's tests run on an Xvfb display with a session bus, as Arch
-- Linux's check(); test() also uses the staged library's non-graphical
-- parts.
-- Split into main (the library, typelib and demo), dev (headers, .so link,
-- pkg-config file, GIR and vapi) and docs (Arch's libshumate-docs).

metadata({
	name = "libshumate",
	repo = "main/gnome",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Map widget for GTK 4",
	website = "https://gitlab.gnome.org/GNOME/libshumate",
	git = "https://gitlab.gnome.org/GNOME/libshumate",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "James Westman, Corentin Noël, Marcus Lundblad and the libshumate contributors",
		website = "https://gitlab.gnome.org/GNOME/libshumate",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "shumate-demo" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libshumate-1.0.so" },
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
			libs = { "libshumate-1.0.so.1" },
			hints = { dnf = "libshumate", pacman = "libshumate", apt = "libshumate-1.0-1" },
		},
	},
	tags = { "c", "library", "gtk", "maps", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libshumate/" .. series .. "/libshumate-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libshumate/" .. series .. "/libshumate-" .. version .. ".tar.xz",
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
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gperf",
					"zoi:@core/json-glib:dev",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/sqlite",
					"zoi:@core/vala",
					"zoi:@main/cairo:dev",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/protobuf-c:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-glib",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/sqlite",
					"zoi:@main/cairo",
					"zoi:@main/gdk-pixbuf2",
					"zoi:@main/gnome/gtk4",
					"zoi:@main/graphene",
					"zoi:@main/libsoup3",
					"zoi:@main/pango",
					"zoi:@main/protobuf-c",
				},
			},
			dev = {
				required = {
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/gnome/libshumate",
					"zoi:@main/libsoup3:dev",
					-- Its .pc files require these.
					"zoi:@core/json-glib:dev",
					"zoi:@main/protobuf-c:dev",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			-- upstream's tests' session bus and display (Arch Linux's checkdepends)
			"zoi:@core/dbus",
			"zoi:@main/xorg/xvfb",
		},
	},
})

local src = "libshumate-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libshumate-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddemos=true", "-Dvector_renderer=true", "-Dgtk_doc=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[meson install -C build --no-rebuild --destdir "$ROOT"]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()); then the staged library:
		-- coordinates are projected onto a map source's tile grid (no
		-- display is needed for that), and the vector renderer is linked
		-- in.
		main = [[
			GTK_A11Y=none dbus-run-session xvfb-run -a -s '-nolisten local' \
				meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libshumate-1.0.so.1"
			readelf -d "$ROOT/usr/lib/libshumate-1.0.so.1" | grep -q 'libprotobuf-c'
			test -s "$ROOT/usr/lib/girepository-1.0/Shumate-1.0.typelib"
			test -x "$ROOT/usr/bin/shumate-demo"
			cat > shumate-test.c <<'EOF'
#include <shumate/shumate.h>
#include <math.h>
int main(void) {
	ShumateMapSource *s = SHUMATE_MAP_SOURCE(shumate_raster_renderer_new_from_url("https://tile.example/{z}/{x}/{y}.png"));
	shumate_map_source_set_tile_size(s, 256);
	shumate_map_source_set_max_zoom_level(s, 19);
	double x = shumate_map_source_get_x(s, 1.0, 0.0);
	double lon = shumate_map_source_get_longitude(s, 1.0, x);
	if (fabs(lon) > 1e-6) return 1;
	if (!shumate_vector_renderer_is_supported()) return 2;
	g_object_unref(s);
	return 0;
}
EOF
			cc -o shumate-test shumate-test.c -I"$SRC" -Ibuild -Ibuild/shumate -L"$ROOT/usr/lib" -l:libshumate-1.0.so.1 -lm \
				$(pkg-config --cflags --libs gtk4 libsoup-3.0)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./shumate-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/shumate-1.0/shumate/shumate.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion shumate-1.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Shumate-1.0.gir"
			test -f "$ROOT/usr/share/vala/vapi/shumate-1.0.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
