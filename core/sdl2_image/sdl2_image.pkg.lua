local version = ZOI.VERSION or "2.8.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball, pinned by the hash in Arch Linux's PKGBUILD and
-- Fedora's sources file (sha512). Its signature (.sig, Sam Lantinga's
-- key) is a DSA key's SHA-1 signature, which Zoi's verifier refuses, so
-- the hash is the trust anchor (as for @core/sdl2-compat).
local sha512 =
	"c2574d83f8ee89b97cc992fe6a579c87a1b9a1aa7a8a3cfb6bf58f10d3880a157d70cd053767cc2ade1bd124e102356a50274d688e24b2e04a375588e54114ac"

-- SDL2_image, the image loading library of SDL2 programs (QEMU's SDL
-- display loads its window icon with it), as Arch Linux builds its
-- sdl2_image: the system's libpng, libjpeg-turbo, libtiff, libwebp,
-- libavif and libjxl, linked rather than loaded at run time, without the
-- bundled stb_image; on @core/sdl2-compat.
--   main: libSDL2_image-2.0.so.0
--   dev:  its header, .so link, pkg-config and CMake files

metadata({
	name = "sdl2_image",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A simple library to load images of various formats as SDL surfaces (Version 2)",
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
		main = { "libSDL2_image-2.0.so" },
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
			libs = { "libSDL2_image-2.0.so.0" },
			hints = { dnf = "SDL2_image", pacman = "sdl2_image", apt = "libsdl2-image-2.0-0" },
		},
	},
	tags = { "c", "library", "graphics", "image", "games" },
	sources = {
		{
			url = "https://github.com/libsdl-org/SDL_image/releases/download/release-"
				.. version
				.. "/SDL2_image-"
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
					"zoi:@core/gcc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/sdl2-compat:dev",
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
					"zoi:@core/sdl2-compat",
					"zoi:@main/libavif",
				},
			},
			dev = {
				required = {
					"zoi:@core/sdl2-compat:dev",
					"zoi:@core/sdl2_image",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python",
		},
	},
})

local src = "SDL2_image-" .. version
local lib_files = { "usr/lib/libSDL2_image-2.0.so.*" }

function build()
	once.run("built", function()
		-- Arch Linux's options: every format linked, no stb_image.
		autotools.configure(src, {
			"--disable-static",
			"--disable-avif-shared",
			"--disable-jpg-shared",
			"--disable-png-shared",
			"--disable-stb-image",
			"--disable-tif-shared",
			"--disable-jxl-shared",
			"--disable-webp-shared",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep(lib_files)
	elseif sub == "dev" then
		files.remove(lib_files)
	end

	zlicense(src .. "/LICENSE.txt")
end

-- The version it reports, and every format's loader initialised (IMG_Init
-- returns the flags it could set up: JPG, PNG, TIF, WEBP, JXL and AVIF).
local check = [==[
import ctypes, sys
img = ctypes.CDLL(sys.argv[1])
class Version(ctypes.Structure):
    _fields_ = [('major', ctypes.c_uint8), ('minor', ctypes.c_uint8), ('patch', ctypes.c_uint8)]
img.IMG_Linked_Version.restype = ctypes.POINTER(Version)
v = img.IMG_Linked_Version().contents
assert '%d.%d.%d' % (v.major, v.minor, v.patch) == sys.argv[2], (v.major, v.minor, v.patch)
flags = 0x01 | 0x02 | 0x04 | 0x08 | 0x10 | 0x20
assert img.IMG_Init(flags) == flags, img.IMG_Init(flags)
img.IMG_Quit()]==]

function test(args)
	local sub = (args and args.sub) or "main"
	-- Upstream has no test suite in the autotools build.
	local checks = {
		main = [[
			lib="$ROOT/usr/lib/libSDL2_image-2.0.so.0"
			for dep in libSDL2-2.0 libpng16 libjpeg libtiff libwebp libavif libjxl; do
				readelf -d "$lib" | grep -q "NEEDED.*$dep"
			done
			python3 -c "$CHECK" "$lib" "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/SDL2/SDL_image.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion SDL2_image)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version, CHECK = check })
	end
	return true
end
