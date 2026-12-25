local version = ZOI.VERSION or "1.10.8"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (which carries the mutest subproject the tests
-- use), from GNOME's server: the GitHub release no longer has it. The hash
-- matches Fedora's sources file (sha512). Upstream does not sign it.
local sha512 =
	"c56dab6712cf58387d0512a213cd0cd456679e46a495ee5cfd9bc25440cda2d72d56974af4e462f3c863869a1e2e506b702f468933045609d35fdf006212c67d"
local series = version:match("^(%d+%.%d+)")

-- Vector, matrix, quaternion and box types for graphics (GTK 4's scene
-- graph, Mutter, GStreamer's OpenGL plugin), built as Arch Linux's
-- graphene: GObject types, introspection data, SIMD code paths the compiler
-- offers (SSE2 on x86-64, NEON on arm64, GCC vectors) and the gtk-doc API
-- reference; upstream's tests run in test() as Arch runs them, without the
-- installed tests. Split into main (the library and typelib), dev (headers,
-- .so link, the platform config header, pkg-config files and GIR) and docs
-- (Arch's graphene-docs).

metadata({
	name = "graphene",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Thin layer of graphic data types",
	website = "https://ebassi.github.io/graphene/",
	git = "https://github.com/ebassi/graphene",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Emmanuele Bassi and the Graphene contributors",
		website = "https://github.com/ebassi/graphene",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgraphene-1.0.so" },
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
			libs = { "libgraphene-1.0.so.0" },
			hints = { dnf = "graphene", pacman = "graphene", apt = "libgraphene-1.0-0" },
		},
	},
	tags = { "c", "library", "graphics", "math", "simd" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/graphene/" .. series .. "/graphene-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/graphene/" .. series .. "/graphene-" .. version .. ".tar.xz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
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
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/graphene",
				},
			},
			docs = {},
		},
	},
})

local src = "graphene-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/graphene-1.0",
	"usr/lib/libgraphene-1.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dgtk_doc=true", "-Dinstalled_tests=false" })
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

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A rotation and a matrix product with the staged library.
		main = [[
			test -e "$ROOT/usr/lib/libgraphene-1.0.so.0"
			test -s "$ROOT/usr/lib/girepository-1.0/Graphene-1.0.typelib"
			cat > graphene-test.c <<'EOF'
#include <graphene.h>
#include <math.h>
int main(void) {
	graphene_matrix_t m;
	graphene_point3d_t p = GRAPHENE_POINT3D_INIT(1.f, 0.f, 0.f), r;
	graphene_matrix_init_rotate(&m, 90.f, graphene_vec3_z_axis());
	graphene_matrix_transform_point3d(&m, &p, &r);
	if (fabsf(r.x) > 1e-5f || fabsf(r.y - 1.f) > 1e-5f) return 1;
	graphene_matrix_t a, b, c;
	graphene_matrix_init_scale(&a, 2.f, 2.f, 2.f);
	graphene_matrix_init_translate(&b, &GRAPHENE_POINT3D_INIT(1.f, 2.f, 3.f));
	graphene_matrix_multiply(&a, &b, &c);
	if (graphene_matrix_get_value(&c, 3, 1) != 2.f) return 2;
	return 0;
}
EOF
			cc -o graphene-test graphene-test.c -I"$SRC/include" -Ibuild/include \
				-L"$ROOT/usr/lib" -l:libgraphene-1.0.so.0 -lm \
				$(pkg-config --cflags --libs gobject-2.0)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./graphene-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/graphene-1.0/graphene.h"
			test -f "$ROOT/usr/lib/graphene-1.0/include/graphene-config.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion graphene-gobject-1.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Graphene-1.0.gir"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/graphene/index.html"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	if sub == "main" then
		-- Upstream's tests, as Arch Linux runs them.
		meson.test("build")
	end
	return true
end
