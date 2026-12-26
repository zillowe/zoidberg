local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"20b05ba1de7659b44d349692cafa3fba87458c42bf3de59cff3a0529cfebfc9c6bb224e9e6d455ca59f2fbd955f7bd79d6d8fa34ce9234b54c14262c8c8edf8d"

-- As Arch Linux builds its qt6-multimedia pkgbase: QtMultimedia, its
-- widgets and QML modules, Qt Spatial Audio (with the bundled Resonance
-- Audio) and Qt Quick 3D spatial audio, PipeWire and PulseAudio audio, and
-- the two media backends, split as Arch Linux splits them:
--   main:      the libraries and QML modules
--   ffmpeg:    the FFmpeg backend (Arch Linux's qt6-multimedia-ffmpeg), the
--              default one, installed with main
--   gstreamer: the GStreamer backend (Arch Linux's
--              qt6-multimedia-gstreamer)
--   dev:       headers, .so links, CMake packages, pkg-config files,
--              mkspecs, metatypes, module descriptions and the static
--              helper libraries
-- Each backend sub-package carries its plugin with its CMake package and
-- private implementation library, as in Arch Linux.

metadata({
	name = "multimedia",
	repo = "main/kde/qt6",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Classes for audio, video, radio and camera functionality",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtmultimedia",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company and the Qt Project",
		website = "https://www.qt.io",
	},
	sub_packages = { "main", "dev", "ffmpeg", "gstreamer" },
	main_subs = { "main", "ffmpeg" },
	sub_bins = {
		main = {},
		dev = {},
		ffmpeg = {},
		gstreamer = {},
	},
	sub_provides = {
		main = {
			"libQt6Multimedia.so",
			"libQt6MultimediaWidgets.so",
			"libQt6MultimediaQuick.so",
			"libQt6SpatialAudio.so",
			"libQt6Quick3DSpatialAudio.so",
		},
		dev = {},
		ffmpeg = {},
		gstreamer = {},
	},
	replaces = { "@main/kde/qt6-multimedia<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6Multimedia.so.6" },
			hints = { dnf = "qt6-qtmultimedia", pacman = "qt6-multimedia" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "multimedia", "audio", "video" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtmultimedia-everywhere-src-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/gcc",
					"zoi:@core/libva",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/vulkan-headers",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@main/gstreamer/gst-plugins-bad:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/quick3d:dev",
					"zoi:@main/kde/qt6/shadertools:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/pipewire:dev",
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
					"zoi:@core/pulseaudio:libs",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/pipewire:libs",
				},
				optional = {
					"zoi:@main/kde/qt6/declarative: QML bindings",
					"zoi:@main/kde/qt6/quick3d: for QtQuick3D.SpatialAudio",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/multimedia",
				},
			},
			ffmpeg = {
				required = {
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libva",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxext",
					"zoi:@core/xorg/libxrandr",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/declarative",
					"zoi:@main/kde/qt6/multimedia",
					"zoi:@main/libglvnd",
				},
			},
			gstreamer = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/pulseaudio:libs",
					"zoi:@main/gstreamer/gst-libav",
					"zoi:@main/gstreamer/gst-plugins-bad:libs",
					"zoi:@main/gstreamer/gst-plugins-base",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer/gst-plugins-good",
					"zoi:@main/gstreamer",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/multimedia",
					"zoi:@main/libglvnd",
				},
			},
		},
	},
})

local src = "qtmultimedia-everywhere-src-" .. version
local dev_files = {
	"usr/include/qt6",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/qt6/metatypes",
	"usr/lib/qt6/mkspecs",
	"usr/lib/qt6/modules",
	"usr/lib/libQt6*.so",
	"usr/lib/libQt6*.prl",
	"usr/lib/libQt6*.a",
}
-- Each plugin sub-package: the plugin and its CMake package.
local plugin_files = {
	ffmpeg = {
		"usr/lib/qt6/plugins/multimedia/libffmpegmediaplugin.so",
		"usr/lib/cmake/Qt6Multimedia/Qt6QFFmpegMediaPlugin*.cmake",
		"usr/include/qt6/QtFFmpegMediaPluginImpl",
		"usr/lib/cmake/Qt6FFmpegMediaPluginImplPrivate",
		"usr/lib/libQt6FFmpegMediaPluginImpl.a",
		"usr/lib/libQt6FFmpegMediaPluginImpl.prl",
		"usr/lib/qt6/metatypes/qt6ffmpegmediapluginimplprivate_metatypes.json",
		"usr/lib/qt6/mkspecs/modules/qt_lib_ffmpegmediapluginimpl_private.pri",
		"usr/lib/qt6/modules/FFmpegMediaPluginImplPrivate.json",
	},
	gstreamer = {
		"usr/lib/qt6/plugins/multimedia/libgstreamermediaplugin.so",
		"usr/lib/cmake/Qt6Multimedia/Qt6QGstreamerMediaPlugin*.cmake",
		"usr/include/qt6/QtGstreamerMediaPluginImpl",
		"usr/lib/cmake/Qt6GstreamerMediaPluginImplPrivate",
		"usr/lib/libQt6GstreamerMediaPluginImpl.a",
		"usr/lib/libQt6GstreamerMediaPluginImpl.prl",
		"usr/lib/qt6/metatypes/qt6gstreamermediapluginimplprivate_metatypes.json",
		"usr/lib/qt6/mkspecs/modules/qt_lib_gstreamermediapluginimpl_private.pri",
		"usr/lib/qt6/modules/GstreamerMediaPluginImplPrivate.json",
	},
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			"-DCMAKE_MESSAGE_LOG_LEVEL=STATUS",
		})
		-- As Arch Linux: the static helper libraries keep regular object
		-- code next to LTO bytecode.
		sh.run([[cmake -S "$SRC" -B build -DCMAKE_CXX_FLAGS="${CXXFLAGS:-} -ffat-lto-objects"]], { SRC = src })
		cmake.build("build")
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-multimedia" or ("qt6-multimedia-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSES/* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		for _, paths in pairs(plugin_files) do
			files.remove(paths)
		end
		files.remove(dev_files)
	elseif sub == "dev" then
		for _, paths in pairs(plugin_files) do
			files.remove(paths)
		end
		files.keep(dev_files)
	else
		files.keep(plugin_files[sub])
	end
	licenses(sub)
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged libraries link QtCore; the plugins, QML modules and tools
		-- are in place.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libQt6Multimedia.so.6"
			test -e "$ROOT/usr/lib/libQt6SpatialAudio.so.6"
			readelf -d "$ROOT/usr/lib/libQt6Multimedia.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/QtMultimedia/qmldir"
			test ! -e "$ROOT/usr/lib/qt6/plugins/multimedia/libffmpegmediaplugin.so"
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtMultimedia/QMediaPlayer"
			test -f "$ROOT/usr/lib/cmake/Qt6Multimedia/Qt6MultimediaConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6Multimedia)" = "$VER"
			test ! -e "$ROOT/usr/lib/libQt6FFmpegMediaPluginImpl.a"
		]],
		ffmpeg = [[
			readelf -d "$ROOT/usr/lib/qt6/plugins/multimedia/libffmpegmediaplugin.so" | grep -q 'libavcodec'
			test -f "$ROOT/usr/lib/cmake/Qt6Multimedia/Qt6QFFmpegMediaPluginConfig.cmake"
			test -f "$ROOT/usr/lib/libQt6FFmpegMediaPluginImpl.a"
		]],
		gstreamer = [[
			readelf -d "$ROOT/usr/lib/qt6/plugins/multimedia/libgstreamermediaplugin.so" | grep -q 'libgstreamer-1.0'
			test -f "$ROOT/usr/lib/cmake/Qt6Multimedia/Qt6QGstreamerMediaPluginConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
