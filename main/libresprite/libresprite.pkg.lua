local version = ZOI.VERSION or "1.3"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- Upstream's release tarball with its submodules (simpleini and flic); the
-- hash matches Alpine Linux's APKBUILD. Upstream does not sign it.
local sha512 =
	"942fca43b31a100c121d388d35d8607f2df42dae26ce79e3bed431d34a4abc80f1af51e6aeaf0f6d0fb7cadf97aed8987751fec1d8b61a1560e8bb4997b56520"
-- The digest GitHub publishes for the file.
local sha256 = "21e149950cc15a551be303440d7721fc180561ffb0918e8aee95ee370b9bf47b"

-- LibreSprite, the fork of the last free version of Aseprite, built as Arch
-- Linux, Fedora and Alpine Linux build it: with SDL 2 (sdl2-compat), WebP
-- and the desktop files with the thumbnailer. RELEASE_TAG and
-- RELEASE_VERSION, which upstream's release workflow sets, make it report
-- its version instead of "1.2-dev". The small libraries upstream carries
-- (QuickJS with its own changes, modp_b64, observable, delta, EasyTab,
-- simpleini, qoi) are not packaged. The unit tests are left out: upstream's
-- workflows do not run them either; test() exports a sprite instead.

metadata({
	name = "libresprite",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Animated sprite editor and pixel art tool",
	website = "https://libresprite.github.io/",
	git = "https://github.com/LibreSprite/LibreSprite",
	-- LibreSprite is GPL-2.0-only with libraries of its own under MIT; the
	-- others are the bundled ones, and OFL-1.1 the fonts.
	license = "GPL-2.0-only AND MIT AND BSD-3-Clause AND Unlicense AND OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Capello and the LibreSprite contributors",
		website = "https://libresprite.github.io/",
	},
	bins = { "libresprite", "libresprite-thumbnailer" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "libresprite" },
		hints = { dnf = "libresprite", pacman = "libresprite" },
	},
	tags = { "cpp", "gui", "graphics", "pixel-art", "animation", "games" },
	sources = {
		{
			url = "https://github.com/LibreSprite/LibreSprite/releases/download/v"
				.. version
				.. "/SOURCE.CODE.%2B.submodules.tar.gz",
			name = "libresprite-" .. version .. ".tar.gz",
			sha512 = sha512,
			sha256 = sha256,
			-- The tarball has no top-level directory.
			extract = "libresprite-src",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/giflib:dev",
					"zoi:@core/libarchive",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					-- pkg-config finds SDL2_image only with it
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/ninja",
					"zoi:@core/pixman:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/sdl2-compat:dev",
					"zoi:@core/sdl2_image:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/zlib",
					"zoi:@main/tinyxml2:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python",
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/coreutils",
			"zoi:@core/curl",
			"zoi:@core/freetype2",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/giflib",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/libarchive",
			"zoi:@core/libjpeg-turbo",
			"zoi:@core/libpng",
			"zoi:@core/libwebp",
			"zoi:@core/pixman",
			"zoi:@core/sdl2-compat",
			"zoi:@core/sdl2_image",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxi",
			"zoi:@core/zlib",
			"zoi:@main/tinyxml2",
		},
	},
})

local src = "libresprite-src"

function prepare()
	-- The release tarball was packed from a used checkout and carries a
	-- compiled header, which GCC would take instead of config.h if it was
	-- made by a compatible build of GCC.
	sh.run([[rm "$SRC/src/config.h.gch"]], { SRC = src })
end

function build()
	cmake.configure(src, "build", {
		"-DRELEASE_TAG=ON",
		"-DRELEASE_VERSION=" .. version,
		"-DUSE_SDL2_BACKEND=ON",
		"-DWITH_DESKTOP_INTEGRATION=ON",
		"-DWITH_WEBP_SUPPORT=ON",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zdoc(src .. "/README.md")
	zdoc(src .. "/SCRIPTING.md")
	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/docs/licenses/MIT.txt")
	zlicense(src .. "/docs/licenses/delta-LICENSE.txt")
	zlicense(src .. "/docs/licenses/quickjs-amalgam-LICENSE.txt")
	zlicense(src .. "/data/fonts/OFL.txt")
	zlicense(src .. "/third_party/EasyTab/LICENSE", "EasyTab-LICENSE.txt")
	zlicense(src .. "/third_party/modp_b64/LICENSE", "modp_b64-LICENSE.txt")
	zlicense(src .. "/third_party/observable/LICENSE.txt", "observable-LICENSE.txt")
end

function test()
	-- The staged program, without its interface: a PNG image (2x2 pixels,
	-- written by Python) saved as a sprite, and the sprite exported as a
	-- sheet scaled to 4x4.
	sh.run(
		[=[
		export HOME="$(mktemp -d "$PWD/libresprite-home.XXXXXX")"
		export SDL_VIDEODRIVER=dummy
		L="$ROOT/usr/bin/libresprite"
		"$L" --version | grep -qF "LibreSprite $VER"
		python3 -I - "$HOME/in.png" <<'PY'
import struct, sys, zlib
def chunk(kind, data):
    return struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))
rows = b''.join(b'\0' + bytes((255, 0, 0, 255, 0, 0, 255, 255)) for _ in range(2))
open(sys.argv[1], 'wb').write(
    b'\x89PNG\r\n\x1a\n'
    + chunk(b'IHDR', struct.pack('>IIBBBBB', 2, 2, 8, 6, 0, 0, 0))
    + chunk(b'IDAT', zlib.compress(rows))
    + chunk(b'IEND', b''))
PY
		"$L" -b "$HOME/in.png" --save-as "$HOME/sprite.ase"
		"$L" -b "$HOME/sprite.ase" --scale 2 --sheet "$HOME/out.png"
		python3 -I - "$HOME/out.png" <<'PY'
import struct, sys
d = open(sys.argv[1], 'rb').read()
assert d[:8] == b'\x89PNG\r\n\x1a\n'
assert struct.unpack('>II', d[16:24]) == (4, 4), struct.unpack('>II', d[16:24])
PY
		test -s "$ROOT/usr/share/applications/libresprite.desktop"
		test -s "$ROOT/usr/share/libresprite/data/gui.xml"
		rm -rf "$HOME"
	]=],
		{ VER = version }
	)
	return true
end
