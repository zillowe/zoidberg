local version = ZOI.VERSION or "3.4.22"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball, pinned by the hash in Arch Linux's PKGBUILD (sha512;
-- Alpine Linux's APKBUILD, Fedora's sources and Gentoo's Manifest have the
-- same one). Its signature (.sig, Sam Lantinga's key) is a DSA key's
-- SHA-1 signature, which Zoi's verifier refuses, so the hash is the trust
-- anchor.
local sha512 =
	"929dc9e8b8ef75eed1a54cb8d9cecdcf6b47e56851ae47323499361cef96d5f1469a4f7109d9fe37fa50c83737972957e974a3309764a07e78dfd973f89ee447"

-- As Arch Linux: CMake, shared only, no RPATH, the tests built (Arch Linux
-- installs testcontroller, the gamepad tester) and run. Every back end
-- SDL can load at run time is loaded that way (SDL_DEPS_SHARED, upstream's
-- default), so libSDL3 links only the C library and each back end works
-- when its library is installed:
--   video: Wayland (with libdecor's decorations), X11, KMSDRM (libdrm and
--          @main/mesa's libgbm), offscreen; OpenGL, OpenGL ES and EGL
--          (@main/libglvnd), Vulkan (@core/vulkan-icd-loader)
--   audio: PipeWire, PulseAudio, ALSA, JACK, sndio
--   input: libudev hotplug, libusb for the HIDAPI gamepad drivers (SDL's
--          own hidapi copy; Arch Linux's hidapi dependency is not used),
--          IBus and fcitx over D-Bus; fribidi and libthai for X11 text
-- So the headers of @main/pipewire, @main/libdecor, @main/mesa (gbm) and
-- @main/libglvnd (egl.pc, which the Wayland check asks for) are build
-- dependencies, but none of them is needed to run: they are optional, as
-- in Arch Linux, except libglvnd, which Arch Linux makes required (libgl)
-- and which stays optional here because SDL loads libGL and libEGL itself.
-- The X11 libraries and libusb are required, as Arch Linux has them. IBus
-- support needs only @main/ibus's headers (SDL talks to the IBus daemon
-- over D-Bus), so IBus is optional at run time. Off: liburing (not in Arch
-- Linux's build either).
--
-- core/sdl2-compat runs the SDL2 API on it, which core/ffmpeg's ffplay and
-- sdl2 output device use.

-- First build: while true, the build goes without @main/pipewire (no
-- PipeWire audio driver, -DSDL_PIPEWIRE=OFF; PulseAudio still plays
-- through pipewire-pulse): @main/pipewire needs this package through
-- its dependencies, a cycle among packages never published before.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = true

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "sdl3",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Library for portable low-level access to video, audio, keyboard, mouse and gamepads (version 3)",
	website = "https://www.libsdl.org/",
	git = "https://github.com/libsdl-org/SDL",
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
	-- main: libSDL3.so.0 and testcontroller
	-- dev: the headers, libSDL3.so, libSDL3_test.a (the test framework),
	-- the CMake and pkg-config files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "testcontroller" },
		dev = {},
	},
	sub_provides = {
		main = { "libSDL3.so" },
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
			libs = { "libSDL3.so.0" },
			hints = { dnf = "SDL3", pacman = "sdl3", apt = "libsdl3-0" },
		},
	},
	tags = { "c", "library", "multimedia", "graphics", "audio", "input", "games" },
	sources = {
		{
			url = "https://github.com/libsdl-org/SDL/releases/download/release-"
				.. version
				.. "/SDL3-"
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
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/cmake",
					"zoi:@core/dbus",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/jack2:dev",
					"zoi:@core/libdrm",
					"zoi:@core/libthai",
					"zoi:@core/libusb",
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/patchelf",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/sndio:dev",
					-- libudev.h
					"zoi:@core/systemd",
					"zoi:@core/vulkan-headers",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/xorg/libxss:dev",
					"zoi:@core/xorg/libxtst:dev",
					-- headers only: these are loaded at run time (or, for
					-- IBus, reached over D-Bus)
					"zoi:@main/ibus:dev",
					"zoi:@main/libdecor",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
					full_build_only("zoi:@main/pipewire:dev"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libusb",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxrender",
				},
				optional = {
					"zoi:@core/wayland: the Wayland video driver",
					"zoi:@core/libxkbcommon: the Wayland video driver",
					"zoi:@main/libdecor: Wayland client-side decorations",
					"zoi:@main/libglvnd: OpenGL, OpenGL ES and EGL",
					"zoi:@main/mesa: the KMSDRM video driver (libgbm)",
					"zoi:@core/libdrm: the KMSDRM video driver",
					"zoi:@core/vulkan-icd-loader: Vulkan and the GPU API",
					"zoi:@main/pipewire:libs: the PipeWire audio driver",
					"zoi:@core/pulseaudio:libs: the PulseAudio audio driver",
					"zoi:@core/alsa/lib: the ALSA audio driver",
					"zoi:@core/jack2: the JACK audio driver",
					"zoi:@core/sndio: the sndio audio driver",
					"zoi:@core/dbus: input methods (IBus, fcitx), screen saver inhibition and portals",
					"zoi:@main/ibus: the IBus input method framework",
					"zoi:@core/systemd:libs: device hotplug through libudev",
					"zoi:@core/xorg/libxfixes: X11 pointer barriers and clipboard",
					"zoi:@core/xorg/libxrandr: X11 display modes",
					"zoi:@core/xorg/libxss: X11 screen saver control",
					"zoi:@core/xorg/libxtst: X11 input injection",
					"zoi:@core/fribidi: right-to-left text in the X11 text input",
					"zoi:@core/libthai: Thai text in the X11 text input",
				},
			},
			dev = {
				required = {
					"zoi:@core/sdl3",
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

local src = "SDL3-" .. version
local build_dir = "build"

function build()
	once.run("built", function()
		cmake.configure(src, build_dir, {
			"-DSDL_STATIC=OFF",
			"-DSDL_RPATH=OFF",
			"-DSDL_TESTS=ON",
			"-DSDL_DEPS_SHARED=ON",
			"-DSDL_WAYLAND=ON",
			"-DSDL_WAYLAND_LIBDECOR=ON",
			"-DSDL_X11=ON",
			"-DSDL_KMSDRM=ON",
			"-DSDL_VULKAN=ON",
			first_build and "-DSDL_PIPEWIRE=OFF" or "-DSDL_PIPEWIRE=ON",
			"-DSDL_PULSEAUDIO=ON",
			"-DSDL_ALSA=ON",
			"-DSDL_JACK=ON",
			"-DSDL_SNDIO=ON",
			"-DSDL_DBUS=ON",
			"-DSDL_LIBUDEV=ON",
			"-DSDL_HIDAPI_LIBUSB=ON",
			"-DSDL_IBUS=ON",
			"-DSDL_LIBURING=OFF",
		})
		cmake.build(build_dir)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole (with Arch Linux's testcontroller), then each
	-- sub-package keeps its files; the license goes through zlicense().
	cmake.install(build_dir)
	sh.run(
		[[
		install -D -m755 "$BUILD/test/testcontroller" "$ROOT/usr/bin/testcontroller"
		# CMake does not install it, so it still has the build directory in
		# its run path.
		patchelf --remove-rpath "$ROOT/usr/bin/testcontroller"
		rm -rf "$ROOT/usr/share/licenses"
	]],
		{ BUILD = build_dir }
	)
	if sub == "main" then
		files.keep({ "usr/lib/libSDL3.so.*", "usr/bin" })
	elseif sub == "dev" then
		files.keep({
			"usr/include",
			"usr/lib/libSDL3.so",
			"usr/lib/libSDL3_test.a",
			"usr/lib/cmake",
			"usr/lib/pkgconfig",
		})
	end

	zlicense(src .. "/LICENSE.txt")
end

-- The drivers compiled in (each listed whether or not its library is
-- installed), and the dummy drivers initialised.
local drivers = [==[
import ctypes, sys
sdl = ctypes.CDLL(sys.argv[1])
sdl.SDL_GetVideoDriver.restype = ctypes.c_char_p
sdl.SDL_GetAudioDriver.restype = ctypes.c_char_p
sdl.SDL_GetError.restype = ctypes.c_char_p
video = {sdl.SDL_GetVideoDriver(i).decode() for i in range(sdl.SDL_GetNumVideoDrivers())}
audio = {sdl.SDL_GetAudioDriver(i).decode() for i in range(sdl.SDL_GetNumAudioDrivers())}
want_audio = {'pulseaudio', 'alsa', 'jack', 'sndio', 'dummy'}
if sys.argv[3] == '0':
    want_audio.add('pipewire')
missing = ({'wayland', 'x11', 'kmsdrm', 'offscreen', 'dummy'} - video) | \
    (want_audio - audio)
assert not missing, (missing, video, audio)
v = sdl.SDL_GetVersion()
assert '%d.%d.%d' % (v // 1000000, v // 1000 % 1000, v % 1000) == sys.argv[2], v
SDL_INIT_AUDIO, SDL_INIT_VIDEO = 0x10, 0x20
assert sdl.SDL_Init(SDL_INIT_AUDIO | SDL_INIT_VIDEO), sdl.SDL_GetError()
sdl.SDL_Quit()]==]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- libSDL3 links nothing but the C library (the back ends are
		-- loaded at run time), and it lists every back end.
		main = [[
			lib="$(ls "$ROOT"/usr/lib/libSDL3.so.0.*)"
			bad="$(readelf -d "$lib" | sed -n 's/.*NEEDED.*\[\(.*\)\]/\1/p' | grep -v -E '^(libc|libm|libpthread|libdl|ld-linux.*)\.so' || true)"
			test -z "$bad" || { echo "linked, not loaded at run time: $bad" >&2; exit 1; }
			SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy python3 -c "$DRIVERS" "$lib" "$VER" "$FIRST_BUILD"
			test -x "$ROOT/usr/bin/testcontroller"
			if readelf -d "$ROOT/usr/bin/testcontroller" | grep -E 'R(UN)?PATH'; then exit 1; fi
			# The IBus and fcitx input method clients are built in.
			grep -aqF 'org.freedesktop.IBus.InputContext' "$lib"
			grep -aqF 'org.freedesktop.portal.Fcitx' "$lib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/SDL3/SDL.h"
			test -f "$ROOT/usr/lib/libSDL3_test.a"
			test -f "$ROOT/usr/lib/cmake/SDL3/SDL3Config.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion sdl3)" = "$VER"
		]],
	}
	-- Upstream's tests (dummy video and audio drivers), once.
	if sub == "main" then
		cmake.test(build_dir)
	end
	if checks[sub] then
		sh.run(checks[sub], {
			VER = version,
			DRIVERS = drivers,
			FIRST_BUILD = first_build and "1" or "0",
		})
	end
	return true
end
