local version = ZOI.VERSION or "0.42.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.42.0 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream signs its git tags (Arch Linux clones them)
-- but publishes no signed tarball.
local sha512 =
	"2ab6c7aae6e5e6352b67f7fda2cd62abe2ff29b08a4c6840dce5e3566db753cc8e90d5a17810ab7b57f685f4d476ca6820bf53cb387dd182bdb3fa41ed9c551e"

-- mpv and libmpv, built as Arch Linux builds them with Meson: every feature
-- whose dependency is installed (Arch's --auto-features auto), and those
-- Arch asks for by name on: libmpv, GLX, CD audio (libcdio-paranoia), DRM,
-- DVB, DVD menus (libdvdnav), libarchive, OpenAL and SDL2 audio, video and
-- gamepads (on sdl2-compat). The rest of Arch's set is named here too, so a
-- missing dependency fails the build instead of quietly dropping a
-- feature: FFmpeg, libplacebo, libass, LuaJIT, MuJS (JavaScript),
-- VapourSynth, Wayland, X11 (with XPresent), EGL, Vulkan, VA-API, VDPAU,
-- PipeWire, PulseAudio, ALSA, JACK (JACK2), Little CMS, uchardet,
-- libbluray, Rubber Band, zimg, libsixel and CUDA interop (the
-- ffnvcodec headers), and the man page (docutils).
-- One difference: libcaca output is on (Arch turns it off), with Alpine
-- Linux's fix for its version check (patches/, matching its sha512sums).
-- core/libplacebo is built without OpenGL, so vo=gpu-next renders through
-- Vulkan only; vo=gpu (mpv's own renderer) still has OpenGL.
-- As Arch Linux, the private entries are dropped from mpv.pc, and
-- upstream's helper scripts (umpv and others) go to /usr/share/mpv/scripts;
-- upstream's unit tests (-Dtests=true) run in test().
-- Split as Fedora splits it: main (the mpv player), libs (libmpv.so.2) and
-- dev (headers, the .so link and the pkg-config file).

metadata({
	name = "mpv",
	repo = "main",
	version = version,
	-- Arch Linux's epoch, which mpv carries from its versioning change.
	epoch = 1,
	revision = "2",
	debug = { sub_package = true },
	description = "Free, open source, and cross-platform media player",
	website = "https://mpv.io/",
	git = "https://github.com/mpv-player/mpv",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The mpv developers",
		website = "https://mpv.io/",
	},
	-- main: the mpv player, its desktop file, icons, man page and scripts
	-- libs: libmpv.so.2
	-- dev: the headers, libmpv.so and the pkg-config file
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "mpv" },
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = { "libmpv.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "mpv" },
			hints = { dnf = "mpv", pacman = "mpv", apt = "mpv" },
		},
		libs = {
			libs = { "libmpv.so.2" },
			hints = { dnf = "mpv-libs", pacman = "mpv", apt = "libmpv2" },
		},
		dev = {
			hints = { dnf = "mpv-devel", pacman = "mpv", apt = "libmpv-dev" },
		},
	},
	tags = { "c", "multimedia", "video", "audio", "player", "library" },
	sources = {
		{
			url = "https://github.com/mpv-player/mpv/archive/v" .. version .. ".tar.gz",
			name = "mpv-v" .. version .. ".tar.gz",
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
					"zoi:@core/curl",
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/ffnvcodec-headers",
					"zoi:@core/gcc",
					"zoi:@core/jack2:dev",
					"zoi:@core/ladspa:dev",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libarchive",
					"zoi:@core/libass:dev",
					"zoi:@core/libbluray:dev",
					"zoi:@core/libdrm",
					"zoi:@core/libdvdnav:dev",
					"zoi:@core/libdvdread:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libplacebo:dev",
					"zoi:@core/libva",
					"zoi:@core/libvdpau",
					"zoi:@core/libxkbcommon",
					"zoi:@core/luajit",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/python/docutils",
					"zoi:@core/rubberband:dev",
					"zoi:@core/sdl2-compat:dev",
					"zoi:@core/uchardet",
					"zoi:@core/vapoursynth",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxss:dev",
					"zoi:@core/xorg/libxv:dev",
					"zoi:@core/zimg:dev",
					"zoi:@core/zlib",
					"zoi:@main/libcaca:dev",
					"zoi:@main/libcdio-paranoia:dev",
					"zoi:@main/libcdio:dev",
					"zoi:@main/libdisplay-info",
					"zoi:@main/libglvnd",
					"zoi:@main/libsixel:dev",
					"zoi:@main/mesa",
					"zoi:@main/mujs",
					"zoi:@main/openal:dev",
					"zoi:@main/pipewire:dev",
					"zoi:@main/xorg/libxpresent:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/glibc",
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/desktop-file-utils",
					"zoi:@main/mpv:libs",
				},
				optional = {
					"zoi:@core/python: the umpv and stats-conv.py helper scripts",
					"zoi:@main/yt-dlp: playing URLs of video sites (the ytdl_hook script)",
				},
			},
			libs = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/curl",
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/glibc",
					"zoi:@core/jack2",
					"zoi:@core/lcms2",
					"zoi:@core/libarchive",
					"zoi:@core/libass",
					"zoi:@core/libbluray",
					"zoi:@core/libdrm",
					"zoi:@core/libdvdnav",
					"zoi:@core/libdvdread",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libplacebo",
					"zoi:@core/libva",
					"zoi:@core/libvdpau",
					"zoi:@core/libxkbcommon",
					"zoi:@core/luajit",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/rubberband",
					"zoi:@core/sdl2-compat",
					"zoi:@core/shaderc",
					"zoi:@core/uchardet",
					"zoi:@core/vapoursynth",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxinerama",
					"zoi:@core/xorg/libxrandr",
					"zoi:@core/xorg/libxss",
					"zoi:@core/xorg/libxv",
					"zoi:@core/zimg",
					"zoi:@core/zlib",
					"zoi:@main/libcaca",
					"zoi:@main/libcdio",
					"zoi:@main/libcdio-paranoia",
					"zoi:@main/libdisplay-info",
					"zoi:@main/libglvnd",
					"zoi:@main/libsixel",
					"zoi:@main/mesa",
					"zoi:@main/mujs",
					"zoi:@main/openal",
					"zoi:@main/pipewire:libs",
					"zoi:@main/xorg/libxpresent",
				},
			},
			dev = {
				required = {
					"zoi:@main/mpv:libs",
				},
			},
		},
	},
})

local src = "mpv-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/meson-libcaca-version.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's arch-meson defaults, with its --auto-features auto
		-- (instead of the enabled of lua-utils/meson.lua) and its options.
		sh.run(
			[[
			meson setup "$SRC" build \
				--prefix=/usr --libdir=lib --libexecdir=lib --sbindir=bin \
				--buildtype=plain --wrap-mode=nodownload -Db_pie=true \
				--auto-features=auto \
				-Dlibmpv=true -Dtests=true -Dbuild-date=false \
				-Dgl-x11=enabled -Dcaca=enabled -Dcdda=enabled -Ddrm=enabled \
				-Ddvbin=enabled -Ddvdnav=enabled -Dlibarchive=enabled -Dopenal=enabled \
				-Dsdl2-audio=enabled -Dsdl2-video=enabled -Dsdl2-gamepad=enabled \
				-Dlua=luajit -Djavascript=enabled -Dvapoursynth=enabled \
				-Dlibcurl=enabled -Djpeg=enabled -Dlibbluray=enabled -Drubberband=enabled \
				-Dzimg=enabled -Duchardet=enabled -Dlcms2=enabled -Dsixel=enabled \
				-Dalsa=enabled -Djack=enabled -Dpipewire=enabled -Dpulse=enabled \
				-Dwayland=enabled -Dx11=enabled -Dxv=enabled -Degl=enabled \
				-Degl-wayland=enabled -Degl-x11=enabled -Degl-drm=enabled -Dgbm=enabled \
				-Ddmabuf-wayland=enabled \
				-Dvulkan=enabled -Dvaapi=enabled -Dvdpau=enabled -Dcuda-interop=enabled \
				-Dmanpage-build=enabled
		]],
			{ SRC = src }
		)
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	-- As Arch Linux: the private entries are only needed for static
	-- linking; the helper scripts and two documents beside the man page.
	sh.run(
		[[
		sed -i -e '/Requires.private/d' -e '/Libs.private/d' "$ROOT/usr/lib/pkgconfig/mpv.pc"
		install -m644 "$SRC"/DOCS/encoding.rst "$SRC"/DOCS/tech-overview.txt -D -t "$ROOT/usr/share/doc/mpv"
		install -m644 "$SRC"/TOOLS/umpv "$SRC"/TOOLS/mpv_identify.sh "$SRC"/TOOLS/stats-conv.py \
			"$SRC"/TOOLS/idet.sh "$SRC"/TOOLS/lua/* -D -t "$ROOT/usr/share/mpv/scripts"
	]],
		{ SRC = src }
	)
	if sub == "libs" then
		files.keep({ "usr/lib/libmpv.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include/mpv", "usr/lib/libmpv.so", "usr/lib/pkgconfig/mpv.pc" })
	elseif sub == "main" then
		files.remove({ "usr/lib/libmpv.so*", "usr/include", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENSE.GPL")
	zlicense(src .. "/LICENSE.LGPL")
	zlicense(src .. "/Copyright")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests (as Arch's check()), then the features the
		-- library was built with: its links, and mpv itself listing the
		-- outputs and decoders. libmujs has no soname, so it is linked by
		-- its path.
		libs = [[
			meson test -C build --print-errorlogs --no-rebuild
			for lib in libavcodec libplacebo libass libluajit libmujs libwayland-client \
				libX11 libXpresent libvulkan libva libvdpau libpipewire libpulse libasound libjack \
				liblcms2 libuchardet libarchive libbluray libcdio librubberband libzimg libsixel \
				libcaca libSDL2-2.0 libopenal libdvdnav libdisplay-info libgbm libEGL libcurl libjpeg; do
				readelf -d "$ROOT"/usr/lib/libmpv.so.* | grep -q "NEEDED.*[[/]$lib[.-]" \
					|| { echo "not linked: $lib" >&2; missing=1; }
			done
			test -z "${missing:-}"
			# VapourSynth is opened at run time.
			grep -qaF 'getVSScriptAPI' "$ROOT"/usr/lib/libmpv.so.*
		]],
		main = [[
			export HOME="$(mktemp -d "$PWD/mpv-home.XXXXXX")"
			export LD_LIBRARY_PATH="$PWD/build"
			M="$ROOT/usr/bin/mpv"
			"$M" --no-config --version | grep -qF "mpv v$VER"
			"$M" --no-config --vo=help | grep -qw gpu-next
			for vo in wlshm dmabuf-wayland x11 xv vdpau vaapi caca sixel drm sdl kitty; do
				"$M" --no-config --vo=help | grep -qw "$vo" || { echo "missing vo: $vo" >&2; exit 1; }
			done
			for ao in pipewire pulse alsa jack openal sdl; do
				"$M" --no-config --ao=help | grep -qw "$ao" || { echo "missing ao: $ao" >&2; exit 1; }
			done
			test -s "$ROOT/usr/share/applications/mpv.desktop"
			test -s "$ROOT/usr/share/man/man1/mpv.1"
			test -s "$ROOT/usr/share/mpv/scripts/umpv"
			rm -rf "$HOME"
		]],
		dev = [[
			test -f "$ROOT/usr/include/mpv/client.h"
			! grep -q 'Libs.private' "$ROOT/usr/lib/pkgconfig/mpv.pc"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
