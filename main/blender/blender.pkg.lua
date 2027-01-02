local version = ZOI.VERSION or "5.3.1"
local sh = REQUIRE("sh")
-- The release's source tarball, with the files upstream keeps in Git LFS;
-- the hash is the one in Fedora's sources file. Upstream publishes an MD5
-- sum and signs nothing.
local sha512 =
	"ef15322f82ac21cacd62f07a9de0331aab5ab7a0825abcc93528d15b719a805495d784897acb92bb4fad720ee8e9e156f6d08b0f8c19454441593f9aad014196"

-- Blender, the 3D creation suite, as Arch Linux builds it: upstream's
-- release options with the system's libraries and Python, without LTO.
-- Left out, as their libraries are not packaged: the Jolt physics engine,
-- KTX textures and meshopt compression (both only for glTF files) and
-- OpenTimelineIO.
--
-- Cycles renders on the CPU, and on NVIDIA (CUDA) and AMD (HIP) GPUs when
-- their toolkit is installed: its kernels are not built here, so Cycles
-- compiles them when it first renders. OptiX, DLSS, HIP RT and oneAPI
-- (Intel) need SDKs that are not packaged.

metadata({
	name = "blender",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	-- As Arch Linux: no LTO, no checks in the C++ library's containers (they
	-- slow down every render), and format warnings stay warnings.
	build_flags = {
		cflags = {
			remove = { "-flto=auto", "-ffat-lto-objects" },
			append = "-Wno-error=format-security",
		},
		cxxflags = { remove = { "-Wp,-D_GLIBCXX_ASSERTIONS" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "3h",
	},
	description = "3D creation suite: modelling, animation, rendering and video editing",
	website = "https://www.blender.org/",
	git = "https://projects.blender.org/blender/blender",
	-- Blender is GPL; the others are those of the libraries in its source
	-- (doc/license in the source).
	license = "GPL-3.0-or-later AND GPL-2.0-or-later AND LGPL-2.1-or-later AND Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND BSL-1.0 AND MIT AND MPL-2.0 AND Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Blender Foundation",
		website = "https://www.blender.org/",
	},
	bins = { "blender", "blender-thumbnailer" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "blender" },
		hints = { dnf = "blender", pacman = "blender", apt = "blender" },
	},
	tags = { "c++", "python", "3d", "graphics", "animation", "rendering", "video", "gui" },
	sources = {
		{
			url = "https://download.blender.org/source/blender-" .. version .. ".tar.xz",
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
					"zoi:@core/dbus",
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/fftw:dev",
					"zoi:@core/fmt",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gmp",
					"zoi:@core/jack2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/libxkbcommon",
					"zoi:@core/llvm",
					"zoi:@core/ninja",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/python/requests",
					"zoi:@core/rubberband:dev",
					"zoi:@core/shaderc",
					"zoi:@core/spirv-headers",
					"zoi:@core/tar",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@core/wayland",
					"zoi:@core/wayland-protocols",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/xorg/libxxf86vm:dev",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/alembic:dev",
					"zoi:@main/blosc:dev",
					"zoi:@main/ceres-solver:dev",
					"zoi:@main/draco:dev",
					"zoi:@main/eigen",
					"zoi:@main/embree:dev",
					"zoi:@main/glog:dev",
					"zoi:@main/imath:dev",
					"zoi:@main/libepoxy",
					"zoi:@main/libglvnd",
					"zoi:@main/libharu:dev",
					"zoi:@main/libspnav:dev",
					"zoi:@main/manifold:dev",
					"zoi:@main/materialx",
					"zoi:@main/materialx:dev",
					"zoi:@main/mold",
					"zoi:@main/onetbb:dev",
					"zoi:@main/openal:dev",
					"zoi:@main/opencolorio:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/openimagedenoise:dev",
					"zoi:@main/openimageio",
					"zoi:@main/openimageio:dev",
					"zoi:@main/openpgl:dev",
					"zoi:@main/openshadinglanguage",
					"zoi:@main/openshadinglanguage:dev",
					"zoi:@main/opensubdiv:dev",
					"zoi:@main/openvdb:dev",
					"zoi:@main/openxr:dev",
					"zoi:@main/potrace:dev",
					"zoi:@main/pugixml:dev",
					"zoi:@main/python/cattrs",
					"zoi:@main/python/numpy",
					"zoi:@main/python/zstandard",
					"zoi:@main/usd",
					"zoi:@main/usd:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/dbus",
			"zoi:@core/ffmpeg:libs",
			"zoi:@core/fftw:libs",
			"zoi:@core/fmt",
			"zoi:@core/freetype2",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libgomp",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/libjpeg-turbo",
			"zoi:@core/libpng",
			"zoi:@core/libsndfile",
			"zoi:@core/libtiff",
			"zoi:@core/libwebp",
			"zoi:@core/libxkbcommon",
			"zoi:@core/llvm:libs",
			"zoi:@core/openjpeg2",
			"zoi:@core/pulseaudio:libs",
			"zoi:@core/python",
			"zoi:@core/python/requests",
			"zoi:@core/rubberband",
			"zoi:@core/shaderc",
			"zoi:@core/vulkan-icd-loader",
			"zoi:@core/wayland",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxfixes",
			"zoi:@core/xorg/libxi",
			"zoi:@core/xorg/libxrender",
			"zoi:@core/xorg/libxxf86vm",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
			"zoi:@main/alembic",
			"zoi:@main/ceres-solver",
			"zoi:@main/embree",
			"zoi:@main/gflags",
			"zoi:@main/glog",
			"zoi:@main/imath",
			"zoi:@main/libepoxy",
			"zoi:@main/libglvnd",
			"zoi:@main/libharu",
			"zoi:@main/libspnav",
			"zoi:@main/manifold",
			"zoi:@main/materialx",
			"zoi:@main/onetbb",
			"zoi:@main/openal",
			"zoi:@main/opencolorio",
			"zoi:@main/openexr",
			"zoi:@main/openimagedenoise",
			"zoi:@main/openimageio",
			"zoi:@main/openpgl",
			"zoi:@main/openshadinglanguage",
			"zoi:@main/opensubdiv",
			"zoi:@main/openvdb",
			"zoi:@main/openxr",
			"zoi:@main/potrace",
			"zoi:@main/pugixml",
			"zoi:@main/python/cattrs",
			"zoi:@main/python/numpy",
			"zoi:@main/python/zstandard",
			"zoi:@main/shared-mime-info",
			"zoi:@main/usd",
			"zoi:@main/xdg-utils",
		},
		optional = {
			"zoi:@core/jack2: sound through JACK",
			"zoi:@main/pipewire: sound through its PulseAudio server",
		},
	},
})

local src = "blender-" .. version
-- The directory of the version's files: 5.3 for 5.3.1.
local series = version:match("^%d+%.%d+")

function prepare()
	-- As Arch Linux: install() has no such option, and CMake 4.5 says so.
	sh.run([[sed -i '/^ *DEPENDS blender$/d' "$SRC/source/creator/CMakeLists.txt"]], { SRC = src })
	-- OpenVDB 14 has no delayed loading, which Blender turns off here.
	sh.run([[sed -i 's/file\.open(delay_load);/file.open();/' "$SRC/source/blender/blenkernel/intern/volume_grid_file_cache.cc"]], { SRC = src })
end

function build()
	-- Upstream's release options, then the changes to them. Without a
	-- library an option needs, the build stops (WITH_STRICT_BUILD_OPTIONS).
	-- gflags is the copy in the source, as in Fedora: Blender's search for
	-- the system's gets in the way of the one Ceres Solver does.
	-- The build information is the time and a Git commit, which a tarball
	-- does not have.
	sh.run(
		[[
		python="$(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])')"
		cmake -S "$SRC" -B build -G Ninja \
			-C "$SRC/build_files/cmake/config/blender_release.cmake" \
			-DCMAKE_BUILD_TYPE=Release \
			-DCMAKE_INSTALL_LIBDIR=lib \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_SKIP_RPATH=ON \
			-DPYTHON_VERSION="$python" \
			-DUSD_ROOT_DIR=/usr \
			-DWITH_BUILDINFO=OFF \
			-DWITH_CPU_CHECK=OFF \
			-DWITH_CYCLES_CUDA_BINARIES=OFF \
			-DWITH_CYCLES_DEVICE_HIPRT=OFF \
			-DWITH_CYCLES_DEVICE_ONEAPI=OFF \
			-DWITH_CYCLES_DEVICE_OPTIX=OFF \
			-DWITH_CYCLES_HIP_BINARIES=OFF \
			-DWITH_CYCLES_ONEAPI_BINARIES=OFF \
			-DWITH_DLSS=OFF \
			-DWITH_INSTALL_PORTABLE=OFF \
			-DWITH_JOLT=OFF \
			-DWITH_KTX=OFF \
			-DWITH_LIBS_PRECOMPILED=OFF \
			-DWITH_LINKER_MOLD=ON \
			-DWITH_MESHOPTIMIZER=OFF \
			-DWITH_OPENTIMELINEIO=OFF \
			-DWITH_PYTHON_INSTALL=OFF \
			-DWITH_STRICT_BUILD_OPTIONS=ON \
			-DWITH_SYSTEM_GFLAGS=OFF \
			-DWITH_SYSTEM_GLOG=ON
		cmake --build build -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	-- This also runs the staged Blender, for its manual page.
	sh.run([[
		DESTDIR="$ROOT" cmake --install build
		python3 -m compileall -q -o 0 -o 1 -s "$ROOT" -p / "$ROOT/usr/share/blender"
	]])

	zlicense(src .. "/COPYING")
	zlicense(src .. "/release/text/copyright.txt")
	zlicense(src .. "/doc/license/Apache2-license.txt")
	zlicense(src .. "/doc/license/BSD-2-Clause-license.txt")
	zlicense(src .. "/doc/license/BSD-3-Clause-license.txt")
	zlicense(src .. "/doc/license/Boost-license.txt")
	zlicense(src .. "/doc/license/GPL-license.txt")
	zlicense(src .. "/doc/license/GPL3-license.txt")
	zlicense(src .. "/doc/license/LGPL2.1-license.txt")
	zlicense(src .. "/doc/license/MIT-license.txt")
	zlicense(src .. "/doc/license/MPL2-license.txt")
	zlicense(src .. "/doc/license/Zlib-license.txt")
end

function test()
	-- The staged Blender without a display: Cycles renders the default cube on
	-- the CPU, and the scene goes to USD, Alembic and glTF files.
	sh.run(
		[[
		export HOME="$(mktemp -d)"
		export BLENDER_SYSTEM_RESOURCES="$ROOT/usr/share/blender/$SERIES"
		cat > "$HOME/check.py" <<'PY'
import os
import bpy
out = os.environ["HOME"]
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.device = "CPU"
scene.cycles.samples = 1
scene.render.resolution_x = scene.render.resolution_y = 32
scene.render.filepath = out + "/cube.png"
bpy.ops.render.render(write_still=True)
bpy.ops.wm.usd_export(filepath=out + "/cube.usdc")
bpy.ops.wm.alembic_export(filepath=out + "/cube.abc", as_background_job=False)
bpy.ops.export_scene.gltf(filepath=out + "/cube.glb")
for name in ("cube.png", "cube.usdc", "cube.abc", "cube.glb"):
    assert os.path.getsize(out + "/" + name) > 0, name
PY
		"$ROOT/usr/bin/blender" --version | grep -q "^Blender $VER"
		"$ROOT/usr/bin/blender" --background --factory-startup --python-exit-code 1 --python "$HOME/check.py"
		test -s "$HOME/cube.png"
		rm -r "$HOME"
		test -s "$ROOT/usr/share/applications/blender.desktop"
		test -s "$ROOT/usr/share/man/man1/blender.1"
	]],
		{ VER = version, SERIES = series }
	)
	return true
end
