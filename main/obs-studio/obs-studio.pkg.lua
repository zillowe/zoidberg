local version = ZOI.VERSION or "33.0.3"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archives of the release tag and of the two submodules it pins
-- (plugins/obs-browser, plugins/obs-websocket), as Gentoo downloads them;
-- all three hashes match Gentoo's Manifest (sha512). Upstream also attaches
-- a Sources tarball with the submodules to the release, for which only
-- GitHub's own sha256 digest exists and no distribution publishes a hash;
-- Arch Linux builds the git tag. Releases are not signed.
local sha512 =
	"5d2dfb4dcc42019f735af209b94c79b856345cca42e930aeb8e575cae51ce1b82814bacd76739d859180da5c68f10d88fd441dbf4ff8ca09ece8bd6409042509"
local browser_rev = "08a0ada1d77b7003735823ff07cf1be1fb427ac1"
local browser_sha512 =
	"8859ef62fb7477275addbdea1f7fdf066a96ab2686dca1d7aeb47ef79a4f0515f70b1a718d46e580b3fb2ccc3694e978aa431952efd5ff1566e9ea746d2c8cc0"
local websocket_rev = "e28f84975984340e84fc4879cfc05741cc0afde1"
local websocket_sha512 =
	"dbe6fa3b99c1129c8a81c92dbc15790f892d60a60c6a5040e72681257c63ffb77a024a38b2427866e1adbd8434584d86038e25872ec3c917eb00399d8c707b0b"

-- OBS Studio, as Arch Linux builds it: the browser source and docks
-- against the system Chromium Embedded Framework (@main/cef, built from
-- source; FindCEF.cmake and the libcef_dll wrapper sources come with
-- cef:dev, and the plugin's RPATH points at /usr/lib/cef as Arch Linux
-- sets it), obs-websocket (asio, websocketpp, nlohmann-json, qrcodegen),
-- WebRTC/WHIP output (libdatachannel), VST, JACK, Lua (LuaJIT) and Python
-- scripting, PipeWire screen capture, Wayland, VA-API, Intel QSV (oneVPL,
-- x86_64 only), NVENC (the native encoder against ffnvcodec-headers, which
-- loads NVIDIA's driver library at run time), x264, the system RNNoise and
-- SpeexDSP filters, V4L2 with udev, Mbed TLS 3 for RTMPS.
-- Differences from Arch Linux:
--   * The VLC video source is on (as Fedora and Gentoo build it); it opens
--     libvlc (@main/vlc) at run time.
--   * The native SRT/RIST MPEG-TS output is on (librist, srt; as Fedora
--     and Gentoo); Arch Linux turns it off.
--   * The sndio audio source is on (Arch Linux lists sndio but leaves the
--     option at its default, off), and the legacy FFmpeg NVENC encoder too
--     (as Gentoo with nvenc).
--   * No FDK AAC encoder (ENABLE_LIBFDK): @extra/libfdk-aac is non-free
--     and in extra, which main may not link; OBS's FFmpeg AAC encoder is
--     used instead.
-- Off, as in Arch Linux: AJA (libajantv2 is not packaged). DeckLink is on,
-- as everywhere: the SDK headers in the source are BSL-1.0 and the
-- proprietary Desktop Video driver library is only opened at run time when
-- installed. The bundled RNNoise copy is removed so the system one is
-- used.
-- Not run: upstream's tests (Arch Linux runs none). test() checks the
-- staged program's version, which features are linked, and validates the
-- desktop file.
--   main:    obs, obs-ffmpeg-mux, libobs and the other libraries (with
--            their .so links, which third-party plugins link), the plugins,
--            data, desktop file, icons and AppStream metadata
--   browser: the browser source and docks (obs-browser, its helper
--            obs-browser-page), which pull in CEF
--   dev:     the headers, CMake packages and pkg-config files

metadata({
	name = "obs-studio",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Free, open source software for live streaming and recording",
	website = "https://obsproject.com/",
	git = "https://github.com/obsproject/obs-studio",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OBS Project",
		website = "https://obsproject.com/",
	},
	sub_packages = { "main", "browser", "dev" },
	main_subs = { "main", "browser" },
	sub_bins = {
		main = { "obs", "obs-ffmpeg-mux", "obs-nvenc-test" },
		browser = {},
		dev = {},
	},
	sub_provides = {
		main = { "libobs.so", "libobs-frontend-api.so", "libobs-opengl.so" },
		browser = {},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "obs" },
			hints = { dnf = "obs-studio", pacman = "obs-studio", apt = "obs-studio" },
		},
		browser = {
			hints = { dnf = "obs-studio-plugin-browser", pacman = "obs-studio" },
		},
	},
	tags = { "c", "c++", "qt", "gui", "video", "streaming", "recording", "screencast" },
	sources = {
		{
			url = "https://github.com/obsproject/obs-studio/archive/" .. version .. "/obs-studio-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/obsproject/obs-browser/archive/" .. browser_rev .. ".tar.gz",
			name = "obs-browser-" .. browser_rev .. ".tar.gz",
			sha512 = browser_sha512,
		},
		{
			url = "https://github.com/obsproject/obs-websocket/archive/" .. websocket_rev .. ".tar.gz",
			name = "obs-websocket-" .. websocket_rev .. ".tar.gz",
			sha512 = websocket_sha512,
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
					"zoi:@core/pkgconf",
					"zoi:@core/swig",
					"zoi:@main/kde/extra-cmake-modules",
					-- header-only libraries and headers
					"zoi:@core/ffnvcodec-headers",
					"zoi:@core/nlohmann-json",
					"zoi:@main/asio",
					"zoi:@main/simde",
					"zoi:@main/uthash",
					"zoi:@main/websocketpp",
					-- the libraries it links (headers and .so links)
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/curl",
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/glib2:devel",
					"zoi:@core/jack2:dev",
					"zoi:@core/jansson",
					"zoi:@core/libdrm",
					"zoi:@core/librist:dev",
					"zoi:@core/libva",
					"zoi:@core/libvpl:dev",
					"zoi:@core/libxkbcommon",
					"zoi:@core/luajit",
					"zoi:@core/pciutils",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/sndio:dev",
					"zoi:@core/speexdsp:dev",
					"zoi:@core/srt:dev",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@core/v4l-utils:dev",
					"zoi:@core/wayland",
					"zoi:@core/x264:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxcomposite:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/zlib",
					"zoi:@main/cef:dev",
					"zoi:@main/libdatachannel:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/mbedtls3:dev",
					"zoi:@main/pipewire:dev",
					"zoi:@main/qrcodegen:dev",
					"zoi:@main/rnnoise:dev",
					"zoi:@main/vlc:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-wayland:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/curl",
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@core/jansson",
					"zoi:@core/libdrm",
					"zoi:@core/librist",
					"zoi:@core/libva",
					"zoi:@core/libvpl",
					"zoi:@core/libxkbcommon",
					"zoi:@core/luajit",
					"zoi:@core/pciutils",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/python",
					"zoi:@core/speexdsp",
					"zoi:@core/srt",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@core/v4l-utils",
					"zoi:@core/wayland",
					"zoi:@core/x264",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxcb",
					"zoi:@core/xorg/libxcomposite",
					"zoi:@core/xorg/libxinerama",
					"zoi:@core/zlib",
					"zoi:@main/libdatachannel",
					"zoi:@main/libglvnd",
					"zoi:@main/mbedtls3",
					"zoi:@main/pipewire",
					"zoi:@main/qrcodegen",
					"zoi:@main/rnnoise",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-svg",
					-- the Qt platform plugin under Wayland (as Fedora)
					"zoi:@main/kde/qt6-wayland",
				},
				optional = {
					"zoi:@core/jack2: the JACK input client (or @main/pipewire:jack-client)",
					"zoi:@core/sndio: the sndio input client",
					"zoi:@main/vlc:libvlc: the VLC video source",
					"zoi:@main/xdg-desktop-portal: Wayland window and screen capture",
					"zoi:@main/mesa: VA-API hardware encoding (its VA-API drivers)",
					"zoi:@extra/intel-media-driver-nonfree: hardware encoding on recent Intel GPUs",
					"zoi:@extra/nvidia-utils: NVENC hardware encoding",
				},
			},
			browser = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/xorg/libx11",
					"zoi:@main/cef",
					"zoi:@main/obs-studio",
					"zoi:@main/kde/qt6-base",
				},
			},
			dev = {
				required = {
					"zoi:@main/obs-studio",
					"zoi:@main/simde",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/binutils",
			"zoi:@core/pkgconf",
			"zoi:@main/desktop-file-utils",
		},
	},
})

local src = "obs-studio-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}
local browser_files = {
	"usr/lib/obs-modules/core/obs-browser.so",
	"usr/lib/obs-modules/core/obs-browser-page",
	"usr/share/obs/obs-modules/core/obs-browser",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# The submodules in place, as Gentoo does.
			rm -rf plugins/obs-browser plugins/obs-websocket
			mv "../obs-browser-$BROWSER_REV" plugins/obs-browser
			mv "../obs-websocket-$WEBSOCKET_REV" plugins/obs-websocket

			# As Arch Linux: the system CEF's FindCEF.cmake (from cef:dev),
			# and the browser plugin's RPATH at /usr/lib/cef.
			rm cmake/finders/FindCEF.cmake
			sed -e 's|INSTALL_RPATH ".*"|INSTALL_RPATH "/usr/lib/cef/"|' -i plugins/obs-browser/cmake/os-linux.cmake
			grep -q 'INSTALL_RPATH "/usr/lib/cef/"' plugins/obs-browser/cmake/os-linux.cmake

			# As Gentoo: no -Werror in the flags libobs.pc hands to plugins.
			sed -i 's/-Werror //' libobs/cmake/linux/libobs.pc.in

			# The system RNNoise instead of the bundled copy.
			rm -r plugins/obs-filters/rnnoise
		]],
			{ SRC = src, BROWSER_REV = browser_rev, WEBSOCKET_REV = websocket_rev }
		)
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's options (the CEF API version the system CEF declares
		-- last), with the differences listed at the top.
		sh.run(
			[[
			api="$(sed -n 's/.*CEF_API_VERSION_LAST CEF_API_VERSION_\([0-9]\+\).*/\1/p' /usr/include/cef/include/cef_api_versions.h)"
			test -n "$api"
			echo "CEF_API_VERSION=$api"
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None \
				-DCMAKE_COMPILE_WARNING_AS_ERROR=OFF \
				-DOBS_VERSION_OVERRIDE="$VER" \
				-DMbedTLS_DIR=/usr/lib/mbedtls3/cmake/MbedTLS \
				-DENABLE_BROWSER=ON \
				-DCEF_API_VERSION="$api" \
				-DENABLE_WEBSOCKET=ON \
				-DENABLE_WEBRTC=ON \
				-DENABLE_VST=ON \
				-DENABLE_VLC=ON \
				-DENABLE_NEW_MPEGTS_OUTPUT=ON \
				-DENABLE_AJA=OFF \
				-DENABLE_DECKLINK=ON \
				-DENABLE_JACK=ON \
				-DENABLE_SNDIO=ON \
				-DENABLE_ALSA=ON \
				-DENABLE_PULSEAUDIO=ON \
				-DENABLE_PIPEWIRE=ON \
				-DENABLE_WAYLAND=ON \
				-DENABLE_V4L2=ON \
				-DENABLE_UDEV=ON \
				-DENABLE_LIBFDK=OFF \
				-DENABLE_NVENC=ON \
				-DENABLE_FFMPEG_NVENC=ON \
				-DENABLE_QSV11=ON \
				-DENABLE_RNNOISE=ON \
				-DENABLE_SCRIPTING=ON \
				-DENABLE_SCRIPTING_LUA=ON \
				-DENABLE_SCRIPTING_PYTHON=ON
		]],
			{ SRC = src, VER = version }
		)
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(browser_files)
	elseif sub == "browser" then
		files.keep(browser_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	if sub == "main" then
		-- The licenses of the code bundled in libobs and the plugins (as
		-- Fedora collects them).
		zlicense(src .. "/plugins/obs-websocket/LICENSE", "LICENSE.obs-websocket")
		zlicense(src .. "/plugins/obs-outputs/librtmp/COPYING", "COPYING.librtmp")
		zlicense(src .. "/deps/json11/LICENSE.txt", "LICENSE.json11")
		zlicense(src .. "/deps/libcaption/LICENSE.txt", "LICENSE.libcaption")
		zlicense(src .. "/deps/blake2/LICENSE.blake2")
		zlicense(src .. "/libobs/graphics/libnsgif/LICENSE.libnsgif")
		zlicense(src .. "/plugins/decklink/LICENSE.decklink-sdk")
		zlicense(src .. "/plugins/obs-qsv11/obs-qsv11-LICENSE.txt")
	elseif sub == "browser" then
		zlicense(src .. "/plugins/obs-browser/COPYING", "COPYING.obs-browser")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged program reports its version; the libraries the
		-- features need are linked by their plugins; the desktop file is
		-- valid.
		main = [=[
			lib="$ROOT/usr/lib"
			out="$(LD_LIBRARY_PATH="$lib" QT_QPA_PLATFORM=offscreen timeout 60 "$ROOT/usr/bin/obs" --version)"
			printf '%s\n' "$out" | grep -qF "$VER"
			needs() {
				readelf -d "$1" | grep -q "NEEDED.*\[$2" || { echo "$1 does not link $2"; exit 1; }
			}
			needs "$lib/obs-modules/core/obs-webrtc.so" libdatachannel.so
			needs "$lib/obs-modules/core/obs-ffmpeg.so" librist.so
			needs "$lib/obs-modules/core/obs-ffmpeg.so" libsrt.so
			needs "$lib/obs-modules/core/obs-ffmpeg.so" libva.so
			needs "$lib/obs-modules/core/obs-outputs.so" libmbedtls.so
			needs "$lib/obs-modules/core/obs-filters.so" librnnoise.so
			needs "$lib/obs-modules/core/obs-filters.so" libspeexdsp.so
			needs "$lib/obs-modules/core/obs-x264.so" libx264.so
			needs "$lib/obs-modules/core/linux-pipewire.so" libpipewire-0.3.so
			needs "$lib/obs-modules/core/obs-websocket.so" libqrcodegencpp.so
			needs "$lib/obs-modules/core/obs-qsv11.so" libvpl.so
			test -e "$lib/obs-modules/core/vlc-video.so"
			test -e "$lib/obs-modules/core/obs-nvenc.so"
			test -e "$lib/obs-modules/core/decklink.so"
			test -e "$lib/obs-modules/core/linux-jack.so"
			test -e "$lib/obs-modules/core/sndio.so"
			test -e "$lib/obs-scripting/obslua.so"
			test -e "$lib/obs-scripting/_obspython.so"
			! test -e "$lib/obs-modules/core/obs-browser.so"
			desktop-file-validate "$ROOT/usr/share/applications/com.obsproject.Studio.desktop"
		]=],
		browser = [[
			lib="$ROOT/usr/lib/obs-modules/core"
			test -x "$lib/obs-browser-page"
			readelf -d "$lib/obs-browser.so" | grep -q 'NEEDED.*\[libcef.so\]'
			readelf -d "$lib/obs-browser.so" | grep -E 'R(UN)?PATH' | grep -q '/usr/lib/cef'
			readelf -d "$lib/obs-browser-page" | grep -q 'NEEDED.*\[libcef.so\]'
		]],
		dev = [[
			test -f "$ROOT/usr/include/obs/obs-module.h"
			test -f "$ROOT/usr/lib/cmake/libobs/libobsConfig.cmake"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libobs
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
