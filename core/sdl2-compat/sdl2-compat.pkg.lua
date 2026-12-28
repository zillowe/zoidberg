local version = ZOI.VERSION or "2.32.76"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball, pinned by the hash in Arch Linux's PKGBUILD
-- (sha512; Fedora builds GitHub's git archive instead, a different file).
-- Its signature (.sig, Sam Lantinga's key) is a DSA key's SHA-1
-- signature, which Zoi's verifier refuses, so the hash is the trust
-- anchor.
local sha512 =
	"d34d51947472cb5902ae9068621882867c9f8a875c0970a21512d97000f958d68a39859dc3a960b5a9b61e25e114374346c39ab6e0e941f71bb1b6a8c4183435"

-- As Arch Linux: the SDL2 API and ABI (libSDL2-2.0.so.0) on top of
-- @core/sdl3, which it loads at run time, built with CMake, with Arch
-- Linux's sdl2.pc link to sdl2-compat.pc so that programs asking for
-- sdl2 find it. Upstream's tests are built and run. There is no separate
-- SDL2 package: this is SDL2 here, as in Arch Linux.
--
-- core/ffmpeg's ffplay and sdl2 output device link it (--enable-sdl2).

metadata({
	name = "sdl2-compat",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An SDL2 compatibility layer that uses SDL3 behind the scenes",
	website = "https://github.com/libsdl-org/sdl2-compat",
	git = "https://github.com/libsdl-org/sdl2-compat",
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
	-- main: libSDL2-2.0.so.0
	-- dev: the headers, libSDL2.so, libSDL2main.a, libSDL2_test.a,
	-- sdl2-config, sdl2.m4, the CMake and pkg-config files (sdl2-compat.pc
	-- and the sdl2.pc link)
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "sdl2-config" },
	},
	sub_provides = {
		main = { "libSDL2-2.0.so" },
		-- A link to sdl2-compat.pc, which Zoi records since 1.42.0.
		dev = { "pkgconfig:sdl2 = " .. version },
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
			libs = { "libSDL2-2.0.so.0" },
			hints = { dnf = "sdl2-compat", pacman = "sdl2-compat", apt = "libsdl2-2.0-0" },
		},
	},
	tags = { "c", "library", "multimedia", "graphics", "audio", "input", "games" },
	sources = {
		{
			url = "https://github.com/libsdl-org/sdl2-compat/releases/download/release-"
				.. version
				.. "/sdl2-compat-"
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
					"zoi:@core/ninja",
					"zoi:@core/sdl3:dev",
					-- the X11 window information of SDL_syswm.h
					"zoi:@core/xorg/libx11:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					-- loaded at run time (libSDL3.so.0)
					"zoi:@core/sdl3",
				},
			},
			dev = {
				required = {
					"zoi:@core/sdl2-compat",
					"zoi:@core/sdl3:dev",
					-- SDL_syswm.h includes Xlib's header
					"zoi:@core/xorg/libx11:dev",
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

local src = "sdl2-compat-" .. version
local build_dir = "build"

function build()
	once.run("built", function()
		cmake.configure(src, build_dir, { "-DSDL2COMPAT_TESTS=ON" })
		cmake.build(build_dir)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, with Arch Linux's sdl2.pc link, then each
	-- sub-package keeps its files; the license goes through zlicense().
	cmake.install(build_dir)
	sh.run([[
		ln -s sdl2-compat.pc "$ROOT/usr/lib/pkgconfig/sdl2.pc"
		rm -rf "$ROOT/usr/share/licenses"
	]])
	if sub == "main" then
		files.keep({ "usr/lib/libSDL2-2.0.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libSDL2-2.0.so.*" })
	end

	zlicense(src .. "/LICENSE.txt")
end

-- The SDL2 ABI: the version it reports, and video and audio initialised
-- through SDL3 (its dummy drivers).
local check = [==[
import ctypes, sys
sdl = ctypes.CDLL(sys.argv[1])
class Version(ctypes.Structure):
    _fields_ = [('major', ctypes.c_uint8), ('minor', ctypes.c_uint8), ('patch', ctypes.c_uint8)]
v = Version()
sdl.SDL_GetVersion(ctypes.byref(v))
assert '%d.%d.%d' % (v.major, v.minor, v.patch) == sys.argv[2], (v.major, v.minor, v.patch)
sdl.SDL_GetError.restype = ctypes.c_char_p
sdl.SDL_GetCurrentVideoDriver.restype = ctypes.c_char_p
SDL_INIT_AUDIO, SDL_INIT_VIDEO = 0x10, 0x20
assert sdl.SDL_Init(SDL_INIT_AUDIO | SDL_INIT_VIDEO) == 0, sdl.SDL_GetError()
assert sdl.SDL_GetCurrentVideoDriver() == b'dummy'
sdl.SDL_Quit()]==]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- SDL3 is loaded at run time, not linked.
		main = [[
			lib="$ROOT/usr/lib/libSDL2-2.0.so.0"
			readelf -d "$lib" | grep -q 'SONAME.*libSDL2-2.0.so.0'
			if readelf -d "$lib" | grep -q 'NEEDED.*libSDL3'; then
				echo "libSDL3 is linked, not loaded" >&2
				exit 1
			fi
			SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy python3 -c "$CHECK" "$lib" "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/SDL2/SDL.h"
			test -f "$ROOT/usr/lib/libSDL2main.a"
			test -f "$ROOT/usr/share/aclocal/sdl2.m4"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion sdl2)" = "$VER"
			sh "$ROOT/usr/bin/sdl2-config" --version | grep -qxF "$VER"
		]],
	}
	-- Upstream's tests (SDL3's dummy drivers), once.
	if sub == "main" then
		cmake.test(build_dir)
	end
	if checks[sub] then
		sh.run(checks[sub], { VER = version, CHECK = check })
	end
	return true
end
