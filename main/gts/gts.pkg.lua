local snapshot = "121130"
local version = ZOI.VERSION or ("0.7.6." .. snapshot)
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's last source snapshot (2012-11-30), as Arch Linux, Gentoo and
-- Fedora build it; the hash matches Gentoo's Manifest and Fedora's sources
-- file (sha512). Upstream publishes no signature.
local sha512 =
	"84c38dc345830eea75755d9d55235b6d76786a84c3b9c3b7e057437bf395a9f2687596bbf037afd601b9f31a485d425a371ca5e60680265f10cb414400db4142"

-- The GNU Triangulated Surface library, as Arch Linux builds it (autoreconf,
-- then configure with no options); Graphviz's neato and sfdp use it. The
-- snapshot predates C23, whose function declarations reject its K&R
-- definitions (Gentoo patches them), so it is built as gnu17. As Arch,
-- happrox (surface approximation of a PGM height map) is built with
-- libnetpbm (@core/netpbm).
-- main has the library and the tools; dev the headers, .so link, pkg-config
-- file, autoconf macro and gts-config (as Fedora's gts-devel).

metadata({
	name = "gts",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for 3D surfaces meshed with interconnected triangles",
	website = "https://gts.sourceforge.net/",
	git = "https://sourceforge.net/p/gts/code/",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stéphane Popinet and the GTS contributors",
		website = "https://gts.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"delaunay",
			"gts2dxf",
			"gts2oogl",
			"gts2stl",
			"gts2xyz",
			"gtscheck",
			"gtscompare",
			"gtstemplate",
			"happrox",
			"stl2gts",
			"transform",
		},
		dev = { "gts-config" },
	},
	sub_provides = {
		main = { "libgts-0.7.so" },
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
			libs = { "libgts-0.7.so.5" },
			hints = { dnf = "gts", pacman = "gts", apt = "libgts-0.7-5t64" },
		},
	},
	tags = { "c", "library", "geometry", "graphics", "science" },
	sources = {
		{
			url = "https://gts.sourceforge.net/tarballs/gts-snapshot-" .. snapshot .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libtool",
					"zoi:@core/make",
					-- happrox
					"zoi:@core/netpbm:dev",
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
					"zoi:@core/netpbm",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/gts",
				},
			},
		},
	},
})

local src = "gts-snapshot-" .. snapshot
local dev_files = {
	"usr/bin/gts-config",
	"usr/include",
	"usr/lib/libgts.so",
	"usr/lib/pkgconfig",
	"usr/share/aclocal",
	"usr/share/man/man1/gts-config.1",
}

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-} -std=gnu17"
			cd "$SRC" && ./configure --prefix=/usr --disable-static
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream's test suite is broken (Gentoo restricts it, Fedora ignores
	-- its result). Instead a sphere made with the staged library is written
	-- out, checked by gtscheck and converted to STL and back. main has no
	-- headers or .so link: the headers come from the source tree.
	local checks = {
		main = [[
			inc="$PWD/$SRC/src"
			test -f "$inc/gts.h"
			w="$(mktemp -d "$PWD/gts-test.XXXXXX")"
			cat > "$w/t.c" <<'C'
#include <stdio.h>
#include <gts.h>
int main(void)
{
	GtsSurface *s = gts_surface_new(gts_surface_class(), gts_face_class(),
		gts_edge_class(), gts_vertex_class());
	gts_surface_generate_sphere(s, 3);
	if (gts_surface_face_number(s) < 80 || !gts_surface_is_closed(s))
		return 1;
	FILE *f = fopen("sphere.gts", "w");
	gts_surface_write(s, f);
	fclose(f);
	return 0;
}
C
			cd "$w"
			gcc -I"$inc" $(pkg-config --cflags glib-2.0) t.c -o t \
				-L"$ROOT/usr/lib" -l:libgts-0.7.so.5 $(pkg-config --libs glib-2.0) -lm
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			./t
			"$ROOT/usr/bin/gtscheck" -v < sphere.gts
			"$ROOT/usr/bin/gts2stl" < sphere.gts > sphere.stl
			grep -q '^solid' sphere.stl
			"$ROOT/usr/bin/stl2gts" < sphere.stl > back.gts
			test "$(head -1 back.gts | cut -d' ' -f3)" = "$(head -1 sphere.gts | cut -d' ' -f3)"
			readelf -d "$ROOT/usr/bin/happrox" | grep -q 'NEEDED.*libnetpbm'
			"$ROOT/usr/bin/happrox" --help 2>&1 | grep -qi 'usage'
			cd - >/dev/null
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gts.h"
			test "$(sed -n 's/^Version: //p' "$ROOT/usr/lib/pkgconfig/gts.pc")" = 0.7.6
			test -f "$ROOT/usr/share/aclocal/gts.m4"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
