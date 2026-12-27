local version = ZOI.VERSION or "4.13.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's tag archives of OpenCV and its contrib modules; the hashes match
-- Alpine Linux's APKBUILD (sha512). Upstream does not sign releases. Arch
-- Linux builds OpenCV 5.1 from git tags, for which no tarball hash is
-- published; 4.13 is the release a hash is published for (and the series
-- digiKam 9 is written against).
local sha512 =
	"ad677353cc1a4e51f2b9790724890eb65ec7633e0a658d63862767365b83d46e85791d691733e88c0f53d2b7294029c1b1ad8e5509c27d2edba8af7d63ade21e"
local contrib_sha512 =
	"e8e8588f885ade13db715f79b483b112c8c25b005f07e202ed93d65d5b6abb90fa379808fd9a4c67bec176f1dfdfefefc4a770d5c55441e128f0f7c8ed813297"

-- OpenCV, the computer vision library, with the contrib modules, as Arch
-- Linux configures it: OpenCL, OpenGL, oneTBB, Vulkan, the Qt 6 HighGUI,
-- FFmpeg and GStreamer video, IEEE 1394 cameras, JPEG XL, OpenEXR, WebP and
-- JPEG 2000 images, LAPACK/CBLAS, system protobuf, the non-free algorithms
-- and the Java and Python bindings. digiKam's face detection and
-- recognition and its image quality sorting use it.
-- Left out, with the reason:
--   CUDA and cuDNN: not free software (Arch Linux's opencv-cuda).
--   The HDF5 and VTK (viz) modules, and sfm (Ceres, glog, gflags): those
--     libraries are not packaged.
--   Intel IPP (ippicv) and the G-API module's ADE, the xfeatures2d and
--     wechat_qrcode modules, and KleidiCV on arm64: their CMake downloads
--     prebuilt libraries, sources or model files at configure time,
--     outside the recipe's hashed sources (the face module's landmark
--     model download likewise fails without network and is skipped).
--   The samples (Arch Linux's opencv-samples) and the tests.
-- Large build: the 2xlarge runner.
--   main:   the libraries, the opencv_* tools and the data (Haar cascades)
--   dev:    headers, .so links, the CMake package and the pkg-config file
--   python: the cv2 Python module (Arch Linux's python-opencv)
--   java:   the Java bindings (the jar and libopencv_java)

metadata({
	name = "opencv",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Open Source Computer Vision Library",
	website = "https://opencv.org/",
	git = "https://github.com/opencv/opencv",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenCV team",
		website = "https://opencv.org/",
	},
	sub_packages = { "main", "dev", "python", "java" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"opencv_annotation",
			"opencv_interactive-calibration",
			"opencv_model_diagnostics",
			"opencv_version",
			"opencv_visualisation",
			"opencv_waldboost_detector",
		},
		dev = {},
		python = {},
		java = {},
	},
	sub_provides = {
		main = {
			"libopencv_calib3d.so",
			"libopencv_core.so",
			"libopencv_dnn.so",
			"libopencv_features2d.so",
			"libopencv_flann.so",
			"libopencv_highgui.so",
			"libopencv_imgcodecs.so",
			"libopencv_imgproc.so",
			"libopencv_ml.so",
			"libopencv_objdetect.so",
			"libopencv_photo.so",
			"libopencv_video.so",
			"libopencv_videoio.so",
		},
		dev = {},
		python = {},
		java = {},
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
			libs = { "libopencv_core.so.413" },
			hints = { dnf = "opencv", pacman = "opencv", apt = "libopencv-core413" },
		},
		python = {
			hints = { dnf = "python3-opencv", pacman = "python-opencv", apt = "python3-opencv" },
		},
	},
	tags = { "c++", "library", "computer-vision", "image-processing" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	sources = {
		{
			url = "https://github.com/opencv/opencv/archive/" .. version .. "/opencv-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/opencv/opencv_contrib/archive/"
				.. version
				.. "/opencv_contrib-"
				.. version
				.. ".tar.gz",
			sha512 = contrib_sha512,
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
					"zoi:@core/fmt",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/harfbuzz",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/ninja",
					"zoi:@core/nlohmann-json",
					"zoi:@core/ocl-icd",
					"zoi:@core/opencl-headers",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/vulkan-headers",
					"zoi:@core/zlib",
					"zoi:@main/ant",
					"zoi:@main/eigen",
					"zoi:@main/fast-float",
					"zoi:@main/glew:dev",
					"zoi:@main/gstreamer/gst-plugins-base:dev",
					"zoi:@main/gstreamer:dev",
					"zoi:@main/jdk-openjdk",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/lapack",
					"zoi:@main/lapack:cblas",
					"zoi:@main/lapack:lapacke",
					"zoi:@main/libdc1394:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/mesa",
					"zoi:@main/onetbb:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/protobuf:dev",
					"zoi:@main/python/numpy",
					"zoi:@main/tesseract:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libwebp",
					"zoi:@core/openjpeg2",
					"zoi:@core/zlib",
					"zoi:@main/gstreamer/gst-plugins-base:libs",
					"zoi:@main/gstreamer",
					"zoi:@main/lapack",
					"zoi:@main/lapack:cblas",
					"zoi:@main/libdc1394",
					"zoi:@main/libglvnd",
					"zoi:@main/onetbb",
					"zoi:@main/openexr",
					"zoi:@main/protobuf",
					"zoi:@main/tesseract",
				},
				optional = {
					"zoi:@core/ocl-icd: OpenCL acceleration",
					"zoi:@main/kde/qt6/base: the HighGUI module's windows",
				},
			},
			dev = {
				required = {
					"zoi:@main/opencv",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/opencv",
					"zoi:@main/python/numpy",
				},
			},
			java = {
				required = {
					"zoi:@main/opencv",
				},
				optional = {
					"zoi:@main/jdk-openjdk: a Java runtime",
				},
			},
		},
	},
})

local src = "opencv-" .. version
local contrib = "opencv_contrib-" .. version
local split_files = {
	dev = {
		"usr/include",
		"usr/lib/cmake",
		"usr/lib/pkgconfig",
		"usr/lib/libopencv_*.so",
	},
	python = { "usr/lib/python3*" },
	java = {
		"usr/share/java",
		"usr/lib/libopencv_java*.so",
	},
}

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-videoio-fix-build-with-FFmpeg-9.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		local flags = {
			-- As Arch Linux.
			"-DWITH_OPENCL=ON",
			"-DWITH_OPENGL=ON",
			"-DOpenGL_GL_PREFERENCE=LEGACY",
			"-DWITH_TBB=ON",
			"-DWITH_VULKAN=ON",
			"-DWITH_QT=ON",
			"-DWITH_JPEGXL=ON",
			"-DWITH_1394=ON",
			"-DBUILD_TESTS=OFF",
			"-DBUILD_PERF_TESTS=OFF",
			"-DBUILD_EXAMPLES=OFF",
			"-DBUILD_PROTOBUF=OFF",
			"-DPROTOBUF_UPDATE_FILES=ON",
			"-DOPENCV_EXTRA_MODULES_PATH=" .. contrib .. "/modules",
			"-DOPENCV_SKIP_PYTHON_LOADER=ON",
			"-DLAPACK_LIBRARIES=/usr/lib/liblapack.so;/usr/lib/libblas.so;/usr/lib/libcblas.so",
			"-DLAPACK_CBLAS_H=/usr/include/cblas.h",
			"-DLAPACK_LAPACKE_H=/usr/include/lapacke.h",
			"-DOPENCV_GENERATE_PKGCONFIG=ON",
			"-DOPENCV_ENABLE_NONFREE=ON",
			"-DOPENCV_JNI_INSTALL_PATH=lib",
			"-DOPENCV_GENERATE_SETUPVARS=OFF",
			"-DEIGEN_INCLUDE_PATH=/usr/include/eigen3",
			"-Dprotobuf_MODULE_COMPATIBLE=ON",
			"-DBUILD_WITH_DEBUG_INFO=ON",
			-- Not as Arch Linux: nothing is downloaded at configure time
			-- (see the top of this file).
			"-DWITH_IPP=OFF",
			"-DWITH_ADE=OFF",
			"-DWITH_KLEIDICV=OFF",
			"-DBUILD_opencv_xfeatures2d=OFF",
			"-DBUILD_opencv_wechat_qrcode=OFF",
		}
		if SYSTEM.ARCH == "amd64" then
			-- As Arch Linux on x86_64: SSE2 is the baseline, SSE3 and later
			-- are dispatched at run time.
			table.insert(flags, "-DCPU_BASELINE_DISABLE=SSE3")
			table.insert(flags, "-DCPU_BASELINE_REQUIRE=SSE2")
		end
		sh.run(
			-- Release, upstream's default (as Arch Linux): None leaves debug
			-- checks on whose code only a debug build has.
			[[export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/default}"
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=Release ]] .. sh.words(flags),
			{ SRC = src }
		)
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		-- java before dev: libopencv_java*.so matches the .so links' pattern.
		for _, s in ipairs({ "python", "java", "dev" }) do
			files.remove(split_files[s])
		end
	else
		files.keep(split_files[sub])
		if sub == "dev" then
			-- libopencv_java*.so matches the .so links' pattern.
			files.remove({ "usr/lib/libopencv_java*.so" })
		end
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged libraries: the version tool, and an image written and
		-- read back through imgcodecs with the Python bindings below.
		main = [[
			test -e "$ROOT/usr/lib/libopencv_core.so.$VER"
			test -e "$ROOT/usr/lib/libopencv_dnn.so.$VER"
			test -e "$ROOT/usr/lib/libopencv_face.so.$VER"
			test -e "$ROOT/usr/lib/libopencv_text.so.$VER"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/opencv_version" | grep -q "^$VER"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/opencv_version" --verbose > info.txt
			grep -q 'FFMPEG:.*YES' info.txt
			grep -q 'GStreamer:.*YES' info.txt
			grep -q 'GUI:.*QT6' info.txt
			grep -q 'Parallel framework:.*TBB' info.txt
			rm info.txt
			test -f "$ROOT/usr/share/opencv4/haarcascades/haarcascade_frontalface_default.xml"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/opencv4/opencv2/core.hpp"
			test -f "$ROOT/usr/lib/cmake/opencv4/OpenCVConfig.cmake"
			test -L "$ROOT/usr/lib/libopencv_core.so"
			grep -q "^Version: $VER" "$ROOT/usr/lib/pkgconfig/opencv4.pc"
		]],
		python = [=[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$PWD/build/lib" PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
import cv2, numpy as np
assert cv2.__version__ == sys.argv[1], cv2.__version__
img = np.zeros((8, 8, 3), np.uint8)
img[2:6, 2:6] = (0, 0, 255)
ok, buf = cv2.imencode('.png', img)
assert ok
back = cv2.imdecode(buf, cv2.IMREAD_COLOR)
assert (back == img).all()
PY
		]=],
		java = [[
			ls "$ROOT"/usr/share/java/opencv4/opencv-*.jar
			ls "$ROOT"/usr/lib/libopencv_java*.so
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
