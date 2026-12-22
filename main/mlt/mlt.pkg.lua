local version = ZOI.VERSION or "7.42.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (with the Glaxnimate and ThorVG submodules'
-- sources, which Fedora builds the glaxnimate module from); the hash
-- matches Fedora's sources file (SHA512). Arch Linux builds the same tag
-- and submodules from git. Upstream signs nothing.
local sha512 =
	"4f341ccb1aebcdbb220a1eda77ebcf3180cf5425f66dfef85a90a9f664ecc27a6c8db8dd30128d88ac0c5c65eeccf6d399da139dcdc701d0799953981523d2fd"

-- MLT, the multimedia framework under Kdenlive (@main/kde/kdenlive) and
-- Krita's (@main/kde/krita) animation audio, as Arch Linux builds it: the
-- framework (libmlt-7, libmlt++-7), melt, the Python bindings (SWIG) and
-- the modules: avformat (FFmpeg, with libavdevice), core, decklink,
-- frei0r, gdk (gdk-pixbuf, Pango, fontconfig, libexif), glaxnimate (Qt 6,
-- Lottie and Glaxnimate animations), jackrack (JACK, LADSPA and LV2
-- through lilv), kdenlive, movit (OpenGL, @main/movit), normalize, oldfilm,
-- openfx, opencv (@main/opencv's tracking module: Kdenlive's motion
-- tracking), placebo (libplacebo), plus (FFTW, libebur128), plusgpl, qt6,
-- resample (libsamplerate), rnnoise (@main/rnnoise), rtaudio
-- (@main/rtaudio), rubberband, sdl2, sox (@main/sox's effects), vid.stab,
-- vorbis, xine (its deinterlacers) and xml.
-- SDL 1, NDI and spatial audio are off, as in Arch Linux's build.
-- The modules are plugins loaded at run time; as Arch Linux, the
-- libraries only they use are optional dependencies (a module whose
-- library is missing is skipped). Upstream's tests (Qt Test and Kwalify)
-- are off, as Arch Linux; test() runs melt over generated media.
--   main:   libmlt-7, libmlt++-7, melt, the modules and their data
--   dev:    the headers, .so links, pkg-config files and CMake package
--   python: the mlt7 Python module

metadata({
	name = "mlt",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "An open source multimedia framework",
	website = "https://www.mltframework.org",
	git = "https://github.com/mltframework/mlt",
	license = "LGPL-2.1-only AND GPL-2.0-or-later AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Meltytech, LLC and the MLT contributors",
		website = "https://www.mltframework.org",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "melt", "melt-7" },
		dev = {},
		python = {},
	},
	sub_provides = {
		main = { "libmlt-7.so", "libmlt++-7.so" },
		dev = {},
		python = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- dozens of modules, Glaxnimate among them
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "melt" },
			libs = { "libmlt-7.so.7", "libmlt++-7.so.7" },
			hints = { dnf = "mlt", pacman = "mlt", apt = "libmlt7" },
		},
		python = {
			hints = { dnf = "python3-mlt", pacman = "mlt", apt = "python3-mlt" },
		},
	},
	tags = { "c", "c++", "library", "multimedia", "video", "audio", "editing" },
	sources = {
		{
			url = "https://github.com/mltframework/mlt/releases/download/v"
				.. version
				.. "/mlt-"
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
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/fftw:dev",
					"zoi:@core/fontconfig",
					"zoi:@core/frei0r-plugins:dev",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/jack2:dev",
					"zoi:@core/ladspa:dev",
					"zoi:@core/libplacebo:dev",
					"zoi:@core/libsamplerate:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/libxml2",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/rubberband:dev",
					"zoi:@core/sdl2-compat:dev",
					"zoi:@core/swig",
					"zoi:@core/vid.stab:dev",
					"zoi:@core/vulkan-headers",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/zlib",
					"zoi:@main/eigen",
					"zoi:@main/gdk-pixbuf2:dev",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/libebur128:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/libexif:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/lilv:dev",
					"zoi:@main/movit:dev",
					"zoi:@main/opencv:dev",
					"zoi:@main/pango:dev",
					"zoi:@main/rnnoise:dev",
					"zoi:@main/rtaudio:dev",
					"zoi:@main/sox:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/libebur128",
				},
				optional = {
					"zoi:@core/ffmpeg:libs: avformat module",
					"zoi:@core/fftw:libs: plus and qt6 modules",
					"zoi:@core/fontconfig: gdk module",
					"zoi:@core/frei0r-plugins: frei0r effects",
					"zoi:@core/glib2: gdk, jackrack and openfx modules",
					"zoi:@core/jack2: jackrack module (JACK sound output)",
					"zoi:@core/ladspa: LADSPA plugins for the jackrack module",
					"zoi:@core/libplacebo: placebo module",
					"zoi:@core/libsamplerate: resample module",
					"zoi:@core/libvorbis: vorbis module",
					"zoi:@core/libxml2: xml and jackrack modules",
					"zoi:@core/rubberband: rubberband module (audio pitch)",
					"zoi:@core/sdl2-compat: sdl2 module",
					"zoi:@core/vid.stab: vidstab module (video stabilisation)",
					"zoi:@core/xorg/libx11: movit module",
					"zoi:@core/zlib: glaxnimate module",
					"zoi:@main/gdk-pixbuf2: gdk module",
					"zoi:@main/kde/qt6-5compat: qt6 module",
					"zoi:@main/kde/qt6-base: qt6 and glaxnimate modules",
					"zoi:@main/kde/qt6-svg: qt6 module",
					"zoi:@main/libepoxy: movit module",
					"zoi:@main/libexif: gdk and qt6 modules (auto rotation)",
					"zoi:@main/libglvnd: movit module",
					"zoi:@main/lilv: jackrack module (LV2)",
					"zoi:@main/movit: movit module (OpenGL)",
					"zoi:@main/opencv: opencv module (motion tracking)",
					"zoi:@main/pango: gdk module",
					"zoi:@main/rnnoise: rnnoise module",
					"zoi:@main/rtaudio: rtaudio module",
					"zoi:@main/sox: sox module (SoX effects)",
				},
			},
			dev = {
				required = {
					"zoi:@main/mlt",
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/mlt",
				},
			},
		},
	},
})

local src = "mlt-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libmlt-7.so",
	"usr/lib/libmlt++-7.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}
local python_files = { "usr/lib/python3*" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DGPL=ON",
			"-DGPL3=ON",
			"-DBUILD_TESTING=OFF",
			"-DBUILD_DOCS=OFF",
			"-DCLANG_FORMAT=OFF",
			"-DMOD_GLAXNIMATE_QT6=ON",
			"-DMOD_QT6=ON",
			"-DMOD_OPENCV=ON",
			"-DMOD_SOX=ON",
			"-DMOD_SDL1=OFF",
			"-DMOD_NDI=OFF",
			"-DMOD_SPATIALAUDIO=OFF",
			"-DSWIG_PYTHON=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "python" then
		files.keep(python_files)
	end
	zlicense(src .. "/COPYING")
	zlicense(src .. "/GPL", "GPL-2.0")
	zlicense(src .. "/GPLv3", "GPL-3.0")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Every module is built; melt renders a colour clip with a tone
		-- through avformat to a file, and reads it back.
		main = [[
			m="$ROOT/usr/lib/mlt-7"
			for mod in avformat core decklink frei0r gdk glaxnimate-qt6 jackrack kdenlive \
				ladspa movit normalize oldfilm opencv openfx placebo plus plusgpl qt6 resample \
				rnnoise rtaudio rubberband sdl2 sox vidstab vorbis xine xml; do
				test -f "$m/libmlt$mod.so"
			done
			export LD_LIBRARY_PATH="$ROOT/usr/lib" MLT_REPOSITORY="$m" MLT_DATA="$ROOT/usr/share/mlt-7"
			"$ROOT/usr/bin/melt" -version | grep -F "$VER"
			"$ROOT/usr/bin/melt" -query filters | grep -q 'rnnoise'
			"$ROOT/usr/bin/melt" -query filters | grep -q 'rbpitch'
			"$ROOT/usr/bin/melt" -query filters | grep -q 'opencv.tracker'
			"$ROOT/usr/bin/melt" -query filters | grep -q 'sox'
			"$ROOT/usr/bin/melt" color:red out=24 -attach-track tone: \
				-consumer avformat:mlt-test.mkv vcodec=ffv1 acodec=flac s=64x48 frame_rate_num=24
			test -s mlt-test.mkv
			"$ROOT/usr/bin/melt" mlt-test.mkv -consumer xml:mlt-test.xml
			grep -q 'mlt_service">avformat' mlt-test.xml
		]],
		dev = [[
			test -f "$ROOT/usr/include/mlt-7/framework/mlt.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion mlt-framework-7)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/Mlt7/Mlt7Config.cmake"
		]],
		python = [=[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$PWD/build/out/lib" PYTHONPATH="$site" python3 -c 'import mlt7; print(mlt7.mlt_version_get_string())' | grep -F "$VER"
		]=],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
