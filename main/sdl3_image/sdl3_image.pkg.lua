local version = ZOI.VERSION or "3.4.10"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512, SDL3_image). Pinned by hash only: it is signed with Sam
-- Lantinga's DSA-1024 key (1528635D8053A57F77D1E08630A59377A7763BE6),
-- which Zoi rejects.
local sha512 =
	"950abd2f62f7b0c01d6e282422552d073ada7a02c235401849a39404a1e5550e91b7031b13bb609ceeb5ca12ae99a487807cd842a723810c59c842a3121ed73e"

-- Image loading for SDL 3, as Arch Linux builds it: SDL3_image with every
-- format upstream supports, AVIF (libavif), JPEG XL (libjxl, -DSDLIMAGE_JXL=
-- ON as Arch), JPEG (libjpeg-turbo), PNG (libpng), TIFF (libtiff) and WebP
-- (libwebp) on the system libraries, which SDL3_image loads at run time
-- (upstream's default, SDLIMAGE_DEPS_SHARED), and the formats it decodes
-- itself (BMP, GIF, QOI, SVG, TGA, XPM, ...); no vendored libraries
-- (-DSDLIMAGE_VENDORED=OFF), no sample programs and no tests (as Arch).
--   main: the library
--   dev:  headers, .so link, CMake and pkg-config files

metadata({
	name = "sdl3_image",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "SDL3 image loading library",
	website = "https://github.com/libsdl-org/SDL_image",
	git = "https://github.com/libsdl-org/SDL_image",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sam Lantinga and the SDL contributors",
		website = "https://www.libsdl.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libSDL3_image.so" },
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
			libs = { "libSDL3_image.so.0" },
			hints = { dnf = "SDL3_image", pacman = "sdl3_image", apt = "libsdl3-image0" },
		},
	},
	tags = { "c", "library", "sdl", "image" },
	sources = {
		{
			url = "https://github.com/libsdl-org/SDL_image/releases/download/release-"
				.. version
				.. "/SDL3_image-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/sdl3:dev",
					"zoi:@main/libavif:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libwebp",
					"zoi:@core/sdl3",
					"zoi:@main/libavif",
				},
			},
			dev = {
				required = {
					"zoi:@core/sdl3:dev",
					"zoi:@main/sdl3_image",
				},
			},
		},
	},
})

local src = "SDL3_image-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libSDL3_image.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DSDLIMAGE_VENDORED=OFF",
			"-DSDLIMAGE_AVIF=ON",
			"-DSDLIMAGE_JXL=ON",
			"-DSDLIMAGE_TIF=ON",
			"-DSDLIMAGE_WEBP=ON",
			"-DSDLIMAGE_SAMPLES=OFF",
			"-DSDLIMAGE_TESTS=OFF",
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

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library reports the packaged version and loads a QOI
		-- image (decoded by SDL3_image itself) from memory.
		main = [[
			test -e "$ROOT/usr/lib/libSDL3_image.so.0"
			w="$(mktemp -d "$PWD/image-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <SDL3/SDL.h>
#include <SDL3_image/SDL_image.h>
/* A 1x1 RGBA QOI image: header, one QOI_OP_RGBA chunk, end marker. */
static const unsigned char qoi[] = {
	'q', 'o', 'i', 'f', 0, 0, 0, 1, 0, 0, 0, 1, 4, 0,
	0xff, 0x10, 0x20, 0x30, 0xff,
	0, 0, 0, 0, 0, 0, 0, 1
};
int main(void)
{
	SDL_IOStream *io;
	SDL_Surface *s;
	int v = IMG_Version();
	if (SDL_VERSIONNUM_MAJOR(v) != 3)
		return 1;
	io = SDL_IOFromConstMem(qoi, sizeof(qoi));
	if (!io || !IMG_isQOI(io))
		return 2;
	s = IMG_Load_IO(io, true);
	if (!s || s->w != 1 || s->h != 1)
		return 3;
	SDL_DestroySurface(s);
	return 0;
}
EOF
			cc -I"$SRC/include" $(pkg-config --cflags sdl3) "$w/t.c" -o "$w/t" \
				-L"$ROOT/usr/lib" -l:libSDL3_image.so.0 $(pkg-config --libs sdl3)
			SDL_VIDEO_DRIVER=dummy LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/SDL3_image/SDL_image.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion sdl3-image)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/SDL3_image/SDL3_imageConfig.cmake"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
