local version = ZOI.VERSION or "1.3.3"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (upstream attaches no tarball); the
-- hash matches Fedora's sources file (sha512). Upstream publishes no
-- signature.
local sha512 =
	"57349751bfc9020e63042f472d828ddc509f724d0c82cdaf34e2047f6333de192c5a4cc6aed376e98a000bd68b3b05f1c00ca84bf7163a16c6c2860bc33fb8d0"

-- PlutoVG, a small 2D vector graphics library in C (paths, gradients,
-- text through its own TrueType reader, PNG and JPEG reading and PNG
-- writing), built with CMake as a shared library, as Fedora builds it
-- (Arch Linux does not package it). plutosvg renders on it; SDL3_ttf draws
-- color emoji through plutosvg. With Fedora's patch
-- (patches/0001-soversion-cmake.patch) that gives the library its full
-- version, as libplutovg.so.<version> behind libplutovg.so.1.
-- Difference from Fedora: Fedora unbundles the stb headers (stb_image,
-- stb_image_write, stb_truetype); stb is not packaged, so the copies
-- upstream ships in source/ (public domain or MIT) are used. The example
-- program (Fedora's plutovg-samples) is not installed.
--   main: the library
--   dev:  headers, .so link, CMake and pkg-config files

metadata({
	name = "plutovg",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tiny 2D vector graphics library in C",
	website = "https://github.com/sammycage/plutovg",
	git = "https://github.com/sammycage/plutovg",
	-- MIT for PlutoVG; FTL for the rasterizer and stroker taken from
	-- FreeType (source/FTL.TXT); the bundled stb headers are MIT or public
	-- domain (Unlicense).
	license = "MIT AND FTL AND (MIT OR Unlicense)",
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
		main = { "libplutovg.so" },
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
			libs = { "libplutovg.so.1" },
			hints = { dnf = "plutovg", apt = "libplutovg1" },
		},
	},
	tags = { "c", "library", "graphics", "vector" },
	sources = {
		{
			url = "https://github.com/sammycage/plutovg/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "plutovg-" .. version .. ".tar.gz",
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
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/plutovg",
				},
			},
		},
	},
})

local src = "plutovg-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libplutovg.so",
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
			"-DPLUTOVG_BUILD_EXAMPLES=OFF",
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
	zlicense(src .. "/source/FTL.TXT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library draws a filled rectangle and writes it as PNG.
		main = [[
			test -e "$ROOT/usr/lib/libplutovg.so.1"
			test -e "$ROOT/usr/lib/libplutovg.so.$VER"
			w="$(mktemp -d "$PWD/plutovg-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <plutovg.h>
#include <stdio.h>
int main(int argc, char **argv)
{
	plutovg_surface_t *s;
	plutovg_canvas_t *c;
	(void)argc;
	if (plutovg_version() != PLUTOVG_VERSION)
		return 1;
	s = plutovg_surface_create(16, 16);
	c = plutovg_canvas_create(s);
	plutovg_canvas_set_rgb(c, 1, 0, 0);
	plutovg_canvas_rect(c, 2, 2, 12, 12);
	plutovg_canvas_fill(c);
	if (!plutovg_surface_write_to_png(s, argv[1]))
		return 2;
	plutovg_canvas_destroy(c);
	plutovg_surface_destroy(s);
	return 0;
}
EOF
			cc -I"$SRC/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -l:libplutovg.so.1
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t" "$w/out.png"
			head -c 8 "$w/out.png" | od -An -tx1 | grep -q '89 50 4e 47'
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/plutovg/plutovg.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion plutovg)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/plutovg/plutovgConfig.cmake"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
