local version = ZOI.VERSION or "0.0.8"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (upstream attaches no tarball); the
-- hash matches Fedora's sources file (sha512). Upstream publishes no
-- signature.
local sha512 =
	"efb9e315e7a244d2e790cca0a87c9739570c20b0ace38f703330df402f06f2bad05ebbad4c62382601d9b6ac035f8d5111848a10cf4683ddbab6b315cd864820"

-- PlutoSVG, a small SVG renderer in C on the system PlutoVG, made for the
-- SVG glyphs of OpenType color fonts, built as Fedora builds it (Arch Linux
-- does not package it): a shared library with the FreeType integration
-- (-DPLUTOSVG_ENABLE_FREETYPE=ON, the SVG hooks FreeType renders color
-- glyphs through; SDL3_ttf draws color emoji with it), and Fedora's patches
-- (patches/): the header includes <plutovg/plutovg.h>, and the library gets
-- its full version, as libplutosvg.so.<version> behind libplutosvg.so.0.
-- The example programs (Fedora's plutosvg-samples) are not installed.
--   main: the library
--   dev:  headers, .so link, CMake and pkg-config files

metadata({
	name = "plutosvg",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tiny SVG rendering library in C",
	website = "https://github.com/sammycage/plutosvg",
	git = "https://github.com/sammycage/plutosvg",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Samuel Ugochukwu",
		website = "https://github.com/sammycage",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libplutosvg.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libplutosvg.so.0" },
			hints = { dnf = "plutosvg", apt = "libplutosvg0" },
		},
	},
	tags = { "c", "library", "graphics", "svg", "fonts" },
	sources = {
		{
			url = "https://github.com/sammycage/plutosvg/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "plutosvg-" .. version .. ".tar.gz",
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
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/plutovg:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/glibc",
					"zoi:@main/plutovg",
				},
			},
			dev = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@main/plutosvg",
					"zoi:@main/plutovg:dev",
				},
			},
		},
	},
})

local src = "plutosvg-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libplutosvg.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DPLUTOSVG_ENABLE_FREETYPE=ON",
			"-DPLUTOSVG_BUILD_EXAMPLES=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library links FreeType and renders a small SVG document
		-- to a surface of the requested size.
		main = [[
			test -e "$ROOT/usr/lib/libplutosvg.so.0"
			readelf -d "$ROOT/usr/lib/libplutosvg.so.0" | grep -q 'libfreetype'
			readelf -d "$ROOT/usr/lib/libplutosvg.so.0" | grep -q 'libplutovg'
			w="$(mktemp -d "$PWD/plutosvg-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <plutosvg.h>
#include <string.h>
static const char svg[] =
	"<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24'>"
	"<circle cx='12' cy='12' r='10' fill='red'/></svg>";
int main(void)
{
	plutosvg_document_t *d;
	plutovg_surface_t *s;
	if (plutosvg_version() != PLUTOSVG_VERSION)
		return 1;
	d = plutosvg_document_load_from_data(svg, (int)strlen(svg), -1, -1, NULL, NULL);
	if (!d || plutosvg_document_get_width(d) != 24)
		return 2;
	s = plutosvg_document_render_to_surface(d, NULL, -1, -1, NULL, NULL, NULL);
	if (!s || plutovg_surface_get_width(s) != 24)
		return 3;
	if (!plutosvg_ft_svg_hooks())
		return 4;
	plutovg_surface_destroy(s);
	plutosvg_document_destroy(d);
	return 0;
}
EOF
			cc -I"$ROOT/usr/include/plutosvg" $(pkg-config --cflags plutovg freetype2) \
				"$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lplutosvg $(pkg-config --libs plutovg)
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/plutosvg/plutosvg.h"
			test -f "$ROOT/usr/include/plutosvg/plutosvg-ft.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion plutosvg)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/plutosvg/plutosvgConfig.cmake"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
