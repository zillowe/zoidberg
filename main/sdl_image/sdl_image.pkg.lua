local version = ZOI.VERSION or "1.2.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (libsdl.org); the hash matches Arch Linux's
-- PKGBUILD (sha256). Upstream signs nothing.
local sha256 =
	"0b90722984561004de84847744d566809dbb9daf732a9e503b91a1b5a84e5699"

-- SDL_image 1.2, the image loading library for SDL 1.2 (here on
-- @main/sdl12-compat), as Arch Linux builds it: BMP, GIF, JPEG, LBM, PCX,
-- PNG, PNM, TGA, TIFF, XCF, XPM and XV, with libjpeg-turbo, libpng and
-- libtiff. VLC's SDL image decoder uses it (@main/vlc:plugin-sdl).
-- Split into main (the library) and dev (header, .so link and pkg-config
-- file; Arch keeps them in the one package).

metadata({
	name = "sdl_image",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A simple library to load images of various formats as SDL surfaces",
	website = "https://github.com/libsdl-org/SDL_image/tree/SDL-1.2",
	git = "https://github.com/libsdl-org/SDL_image",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sam Lantinga and the SDL developers",
		website = "https://www.libsdl.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libSDL_image-1.2.so" },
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
			libs = { "libSDL_image-1.2.so.0" },
			hints = { dnf = "SDL_image", pacman = "sdl_image", apt = "libsdl-image1.2" },
		},
	},
	tags = { "c", "library", "sdl", "image" },
	sources = {
		{
			url = "https://www.libsdl.org/projects/SDL_image/release/SDL_image-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/sdl12-compat:dev",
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
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/zlib",
					"zoi:@main/sdl12-compat",
				},
			},
			dev = {
				required = {
					"zoi:@main/sdl12-compat:dev",
					"zoi:@main/sdl_image",
				},
			},
		},
	},
})

local src = "SDL_image-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libSDL_image.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			# --foreign: the tarball has no AUTHORS, ChangeLog or NEWS (as Arch Linux).
			cd "$SRC" && AUTOMAKE="automake --foreign" autoreconf --force --install
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library loads a PNG and an XPM into SDL surfaces (SDL 1.2 on
		-- the dummy video driver).
		main = [==[
			python3 - <<'PY'
import struct, zlib
def chunk(t, d):
    return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
raw = b''.join(b'\x00' + b'\xff\x00\x00' * 4 for _ in range(4))
png = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', 4, 4, 8, 2, 0, 0, 0)) \
    + chunk(b'IDAT', zlib.compress(raw)) + chunk(b'IEND', b'')
open('zoi.png', 'wb').write(png)
PY
			cat > img-test.c <<'EOF'
#include <SDL/SDL.h>
#include <SDL/SDL_image.h>
static char *xpm[] = { "2 2 1 1", "a c #00FF00", "aa", "aa" };
int main(void) {
	if (SDL_Init(SDL_INIT_VIDEO) != 0) return 1;
	SDL_Surface *p = IMG_Load("zoi.png");
	if (!p || p->w != 4 || p->h != 4) return 2;
	SDL_Surface *x = IMG_ReadXPMFromArray(xpm);
	if (!x || x->w != 2) return 3;
	if (!IMG_isPNG(SDL_RWFromFile("zoi.png", "rb"))) return 4;
	SDL_Quit();
	return 0;
}
EOF
			cc -o img-test img-test.c $(pkg-config --cflags sdl) -I"$ROOT/usr/include" -L"$ROOT/usr/lib" -lSDL_image $(pkg-config --libs sdl)
			SDL_VIDEODRIVER=dummy LD_LIBRARY_PATH="$ROOT/usr/lib" ./img-test
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/SDL/SDL_image.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion SDL_image)" = "$VER"
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
