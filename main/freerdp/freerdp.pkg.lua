local version = ZOI.VERSION or "3.35.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; hashed from a download: no
-- distribution publishes a hash of it. Upstream signs no tarballs
-- (Arch Linux builds the git tag).
local sha512 =
	"e6b5de642f4ebde4249990de67a23cc22657a04534647f2d0be5a9278369b59803a84d62c6b736960734ffa7ad84d80b07bf97141153a246060e3c5a28ceea6e"
local major = version:match("^(%d+)")

-- FreeRDP 3, the Remote Desktop Protocol implementation, as Arch Linux
-- builds it: the client libraries with every channel (audio in and out
-- through PulseAudio and ALSA, camera redirection, WebAuthn redirection
-- through libfido2, USB redirection, smartcards through PC/SC with
-- emulation, printers through CUPS, drives through FUSE), the SDL 3
-- client (with SDL3_ttf dialogs), the X11 client, the server libraries
-- (gnome-remote-desktop's RDP backend), the proxy and shadow servers, the
-- WinPR tools, FFmpeg/VA-API codecs (H.264, AAC through FFmpeg, swscale),
-- ICU, Kerberos, JPEG/PNG/WebP image support and systemd journal logging;
-- binaries and libraries carry the major version (parallel installable,
-- as Arch); uwac and rdtk are linked in statically. The PKCS#11 support
-- loads modules itself (bundled headers), so Arch's libp11 build
-- dependency is not needed. Upstream's unit tests are not built (as Arch's
-- configuration): test() checks the staged clients and libraries.
--   main: the clients, servers, tools, libraries and plugins
--   dev:  headers, .so links, CMake and pkg-config files

metadata({
	name = "freerdp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Free implementation of the Remote Desktop Protocol (RDP)",
	website = "https://www.freerdp.com/",
	git = "https://github.com/FreeRDP/FreeRDP",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The FreeRDP contributors",
		website = "https://www.freerdp.com/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "sdl-freerdp" .. major, "xfreerdp" .. major, "freerdp-proxy" .. major, "freerdp-shadow-cli" .. major },
		dev = {},
	},
	sub_provides = {
		main = {
			"libfreerdp" .. major .. ".so",
			"libfreerdp-client" .. major .. ".so",
			"libfreerdp-server" .. major .. ".so",
			"libfreerdp-server-proxy" .. major .. ".so",
			"libfreerdp-shadow" .. major .. ".so",
			"libfreerdp-shadow-subsystem" .. major .. ".so",
			"libwinpr" .. major .. ".so",
			"libwinpr-tools" .. major .. ".so",
		},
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
			commands = { "xfreerdp3", "sdl-freerdp3" },
			libs = { "libfreerdp3.so.3", "libwinpr3.so.3" },
			hints = { dnf = "freerdp", pacman = "freerdp", apt = "freerdp3-x11" },
		},
	},
	tags = { "c", "rdp", "remote-desktop", "client", "server" },
	sources = {
		{
			url = "https://github.com/FreeRDP/FreeRDP/archive/" .. version .. "/freerdp-" .. version .. ".tar.gz",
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
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/icu",
					"zoi:@core/jansson",
					"zoi:@core/krb5",
					"zoi:@core/libcbor",
					"zoi:@core/libfido2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libusb",
					"zoi:@core/libva",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxkbcommon",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/pcsclite",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/sdl3:dev",
					"zoi:@core/systemd",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcursor:dev",
					"zoi:@core/xorg/libxdamage:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxkbfile:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@core/xorg/libxv:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/zlib",
					"zoi:@main/cups:dev",
					"zoi:@main/pkcs11-helper:dev",
					"zoi:@main/sdl3_ttf:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/fuse3",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/icu",
					"zoi:@core/jansson",
					"zoi:@core/krb5",
					"zoi:@core/libcbor",
					"zoi:@core/libfido2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libusb",
					"zoi:@core/libva",
					"zoi:@core/libwebp",
					"zoi:@core/libxkbcommon",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/pcsclite",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/sdl3",
					"zoi:@core/sndio",
					"zoi:@core/systemd:libs",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcursor",
					"zoi:@core/xorg/libxdamage",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxfixes",
					"zoi:@core/xorg/libxi",
					"zoi:@core/xorg/libxinerama",
					"zoi:@core/xorg/libxkbfile",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/xorg/libxrender",
					"zoi:@core/xorg/libxtst",
					"zoi:@core/xorg/libxv",
					"zoi:@core/zlib",
					"zoi:@main/cups:libs",
					"zoi:@main/sdl3_ttf",
				},
			},
			dev = {
				required = {
					"zoi:@main/freerdp",
				},
			},
		},
	},
})

local src = "FreeRDP-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/lib*" .. major .. ".so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		-- These events come with SDL 3.6, not 3.4.22 (upstream's 1b67e1ef6e).
		sh.run(
			[[
			grep -q 'SDL_VERSION_ATLEAST(3, 4, 22)' "$SRC/client/SDL/SDL3/sdl_utils.cpp"
			sed -i 's/SDL_VERSION_ATLEAST(3, 4, 22)/SDL_VERSION_ATLEAST(3, 5, 0)/' "$SRC/client/SDL/SDL3/sdl_utils.cpp"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's flags: older plugin code still passes mismatched
		-- pointer types, an error in GCC 14 and later.
		-- FreeRDP refuses the build type None; this one is -O2 -g.
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-} -Wno-incompatible-pointer-types"
			export CXXFLAGS="${CXXFLAGS:-} -Wno-incompatible-pointer-types"
			cmake -S "$SRC" -B build -G Ninja -Wno-dev \
				-DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=RelWithDebInfo \
				-DCMAKE_SKIP_INSTALL_RPATH=ON \
				-DCHANNEL_RDPECAM_CLIENT=ON \
				-DCHANNEL_RDPEWA=ON \
				-DCHANNEL_RDPEWA_CLIENT=ON \
				-DCHANNEL_URBDRC_CLIENT=ON \
				-DPROXY_PLUGINDIR=/usr/lib/freerdp/server/proxy/plugins \
				-DRDTK_FORCE_STATIC_BUILD=ON \
				-DUWAC_FORCE_STATIC_BUILD=ON \
				-DWINPR_UTILS_IMAGE_JPEG=ON \
				-DWINPR_UTILS_IMAGE_PNG=ON \
				-DWINPR_UTILS_IMAGE_WEBP=ON \
				-DWITH_ALSA=ON \
				-DWITH_BINARY_VERSIONING=ON \
				-DWITH_CHANNELS=ON \
				-DWITH_CLIENT_CHANNELS=ON \
				-DWITH_CLIENT_SDL3=ON \
				-DWITH_CLIENT_SDL2=OFF \
				-DWITH_CUPS=ON \
				-DWITH_DSP_FFMPEG=ON \
				-DWITH_FFMPEG=ON \
				-DWITH_FUSE=ON \
				-DWITH_ICU=ON \
				-DWITH_JPEG=ON \
				-DWITH_PCSC=ON \
				-DWITH_PULSE=ON \
				-DWITH_SERVER=ON \
				-DWITH_SERVER_CHANNELS=ON \
				-DWITH_SWSCALE=ON \
				-DWITH_SYSTEMD=ON \
				-DWITH_VAAPI=ON \
				-DWITH_VERBOSE_WINPR_ASSERT=OFF \
				-DWITH_WAYLAND=ON \
				-DWITH_WINPR_TOOLS=ON \
				-DWITH_X11=ON
		]],
			{ SRC = src }
		)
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
		main = [[
			for b in sdl-freerdp xfreerdp freerdp-proxy freerdp-shadow-cli winpr-hash winpr-makecert; do
				test -x "$ROOT/usr/bin/$b$MAJOR"
			done
			for l in freerdp freerdp-client freerdp-server freerdp-server-proxy winpr; do
				test -e "$ROOT/usr/lib/lib$l$MAJOR.so.$MAJOR"
			done
			readelf -d "$ROOT/usr/bin/sdl-freerdp$MAJOR" | grep -q 'libSDL3_ttf'
			readelf -d "$ROOT/usr/lib/libfreerdp$MAJOR.so.$MAJOR" | grep -q 'libavcodec'
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/winpr-hash$MAJOR" -u zoi -p zoi | grep -q .
		]],
		dev = [[
			test -f "$ROOT/usr/include/freerdp$MAJOR/freerdp/freerdp.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion freerdp$MAJOR)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version, MAJOR = major })
	return true
end
