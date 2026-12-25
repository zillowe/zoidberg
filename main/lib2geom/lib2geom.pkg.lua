local version = ZOI.VERSION or "1.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the release tag, as Arch Linux builds it; the hash
-- matches Fedora's sources file (sha512) and Arch Linux's PKGBUILD
-- (sha256). Upstream signs nothing.
local sha512 =
	"26a70d25a752d39c6d59c0f0cb8c0b2cdffe75de24db2079c2388bb19c1ec8caf0f8a189c8671c7e3a4d7e418993ac67fe15f6fd74a6e17f8d005b2e563f178d"

-- lib2geom, Inkscape's 2D geometry library (paths, Béziers, boolean
-- operations, intersections), as Arch Linux builds it: shared, with its
-- GPL-licensed code (as Inkscape uses it), without the Boost.Python
-- bindings. Upstream's tests (Google Test) run in test(), as Arch Linux's
-- check().
-- Split into main (the library) and dev (headers, .so link, pkg-config
-- file and CMake package; Arch keeps them in the one package).

metadata({
	name = "lib2geom",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Easy to use 2D geometry library in C++",
	website = "https://gitlab.com/inkscape/lib2geom",
	git = "https://gitlab.com/inkscape/lib2geom",
	license = "(LGPL-2.1-only OR MPL-1.1) AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The lib2geom developers (Inkscape)",
		website = "https://gitlab.com/inkscape/lib2geom",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "lib2geom.so" },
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
			libs = { "lib2geom.so.1.4.0" },
			hints = { dnf = "lib2geom", pacman = "lib2geom", apt = "lib2geom1.4.0" },
		},
	},
	tags = { "c++", "library", "geometry", "graphics" },
	sources = {
		{
			url = "https://gitlab.com/inkscape/lib2geom/-/archive/"
				.. version
				.. "/lib2geom-"
				.. version
				.. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/boost:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/double-conversion:dev",
					"zoi:@main/gsl:dev",
					"zoi:@main/ragel",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/double-conversion",
					"zoi:@main/gsl",
				},
			},
			dev = {
				required = {
					"zoi:@main/boost:dev",
					"zoi:@main/double-conversion:dev",
					"zoi:@main/gsl:dev",
					"zoi:@main/lib2geom",
				},
			},
		},
	},
})

local src = "lib2geom-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/lib2geom.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-D2GEOM_BOOST_PYTHON=OFF",
			"-D2GEOM_BUILD_SHARED=ON",
			"-D2GEOM_TESTING=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING-LGPL-2.1")
	zlicense(src .. "/COPYING-MPL-1.1")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the staged library
		-- intersects two lines and bounds a circle's path.
		main = [[
			cmake --build build --target test
			test -e "$ROOT/usr/lib/lib2geom.so.1.4.0"
			cat > 2geom-test.cc <<'EOF'
#include <2geom/2geom.h>
#include <2geom/circle.h>
#include <2geom/path.h>
#include <cmath>
int main() {
	Geom::Line a(Geom::Point(0, 0), Geom::Point(1, 1));
	Geom::Line b(Geom::Point(0, 1), Geom::Point(1, 0));
	auto x = a.intersect(b);
	if (x.size() != 1 || !Geom::are_near(x[0].point(), Geom::Point(0.5, 0.5))) return 1;
	Geom::Path p(Geom::Circle(Geom::Point(0, 0), 2));
	Geom::OptRect r = p.boundsExact();
	return (r && std::abs(r->width() - 4) < 1e-6) ? 0 : 2;
}
EOF
			c++ -std=c++20 -o 2geom-test 2geom-test.cc -I"$SRC/include" \
				-L"$ROOT/usr/lib" -l:lib2geom.so.1.4.0 $(pkg-config --cflags --libs glib-2.0 gsl)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./2geom-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/2geom-$VER.0/2geom/2geom.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion 2geom)" = "$VER.0"
			ls "$ROOT"/usr/lib/cmake/2Geom/*.cmake >/dev/null
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
