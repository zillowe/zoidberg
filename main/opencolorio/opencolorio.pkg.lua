local version = ZOI.VERSION or "2.6.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux and Fedora download
-- it; the hash matches both (SHA512). Upstream signs nothing.
local sha512 =
	"fa7a8b2d909ff754b591be2d5dffa6056bdcfc58738876cb7358e329187a30d46cf27c2b1387d57d58cc02248cf07e46f17bb27a532c6b3523c82ef8367f66bf"

-- OpenColorIO, the colour management framework for visual effects and
-- animation, as Arch Linux builds it: libOpenColorIO with every system
-- library (expat, yaml-cpp, Imath, pystring, minizip-ng, lcms2, zlib;
-- OCIO_INSTALL_EXT_PACKAGES=NONE, as Fedora, so nothing is downloaded),
-- the command-line tools (images through OpenEXR; ociodisplay through
-- GLUT and GLEW), the static app helper libraries and the Python bindings
-- (pybind11). Krita (@main/kde/krita) manages colour with it. Unlike Arch
-- Linux, the OpenFX plugin (OCIOColorSpace, OCIODisplayView and
-- OCIOProcessor nodes for OFX hosts) is built too, as the ofx sub-package:
-- OpenFX's C API headers are vendored in files/openfx (14 headers from the
-- OFX_Release_1.5.1 tag; files/openfx/README.md has their provenance: no
-- published hash exists, they are the tag's files as fetched and reviewed,
-- each matching the git blob id in the tag's tree), and
-- patches/ofx-install-location.patch installs the bundle where OFX hosts
-- look (/usr/OFX/Plugins, upstream uses /usr/lib) and names its binary
-- directory per the OFX spec (Linux-$(uname -m): Linux-x86-64 on x86_64,
-- Linux-aarch64 on arm64; upstream writes Linux-x86-64 on every 64-bit
-- Linux). The documentation stays off, as Arch Linux: it needs Sphinx <=
-- 7.1.2 (core has 9.x), recommonmark, sphinx-press-theme, sphinx-tabs
-- and testresources, none packaged. Upstream's CPU tests are built and run
-- in test(); the GPU tests need a display and are off.
--   main:   libOpenColorIO and setup_ocio.sh
--   dev:    the headers, .so link, app helper libraries, pkg-config file and
--           CMake package
--   tools:  ocioarchive, ociobakelut, ociocheck, ..., ociowrite
--   python: PyOpenColorIO
--   ofx:    the OpenFX plugin bundle, /usr/OFX/Plugins/OpenColorIO.ofx.bundle

metadata({
	name = "opencolorio",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A color management framework for visual effects and animation",
	website = "https://opencolorio.org",
	git = "https://github.com/AcademySoftwareFoundation/OpenColorIO",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Contributors to the OpenColorIO Project",
		website = "https://opencolorio.org",
	},
	sub_packages = { "main", "dev", "tools", "python", "ofx" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = {
			"ocioarchive",
			"ociobakelut",
			"ociocheck",
			"ociochecklut",
			"ocioconvert",
			"ociocpuinfo",
			"ociodisplay",
			"ociolutimage",
			"ociomakeclf",
			"ociomergeconfigs",
			"ocioperf",
			"ociowrite",
		},
		python = {},
		ofx = {},
	},
	sub_provides = {
		main = { "libOpenColorIO.so" },
		dev = {},
		tools = {},
		python = {},
		ofx = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- a large C++ library with its unit tests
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
			libs = { "libOpenColorIO.so.2.6" },
			hints = { dnf = "OpenColorIO", pacman = "opencolorio", apt = "libopencolorio2.6" },
		},
		tools = {
			commands = { "ociocheck", "ociobakelut" },
			hints = { dnf = "OpenColorIO-tools", pacman = "opencolorio", apt = "opencolorio-tools" },
		},
		python = {
			hints = { dnf = "python3-opencolorio", pacman = "opencolorio", apt = "python3-opencolorio" },
		},
	},
	tags = { "c++", "library", "color", "graphics", "vfx" },
	sources = {
		{
			url = "https://github.com/AcademySoftwareFoundation/OpenColorIO/archive/v"
				.. version
				.. "/OpenColorIO-"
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
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/lcms2:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/zlib",
					"zoi:@main/freeglut",
					"zoi:@main/glew:dev",
					"zoi:@main/glu",
					"zoi:@main/imath:dev",
					"zoi:@main/libglvnd",
					"zoi:@main/minizip-ng:dev",
					"zoi:@main/openexr:dev",
					"zoi:@main/pystring:dev",
					"zoi:@main/python/pybind11",
					"zoi:@main/yaml-cpp:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
					"zoi:@main/imath",
					"zoi:@main/minizip-ng",
					"zoi:@main/pystring",
					"zoi:@main/yaml-cpp",
				},
			},
			dev = {
				required = {
					"zoi:@main/imath:dev",
					"zoi:@main/opencolorio",
				},
			},
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@main/freeglut",
					"zoi:@main/glew",
					"zoi:@main/glu",
					"zoi:@main/imath",
					"zoi:@main/libglvnd",
					"zoi:@main/opencolorio",
					"zoi:@main/openexr",
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/opencolorio",
				},
			},
			ofx = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/opencolorio",
					"zoi:@main/pystring",
				},
			},
		},
	},
})

local src = "OpenColorIO-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libOpenColorIO.so",
	"usr/lib/libOpenColorIOimageioapphelpers.a",
	"usr/lib/libOpenColorIOoglapphelpers.a",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}
local tools_files = { "usr/bin" }
local python_files = { "usr/lib/python3*" }
local ofx_files = { "usr/OFX" }

function prepare()
	-- The OpenFX headers (files/openfx) and the bundle's location and
	-- architecture directory (patches/).
	sh.run(
		[[
		cp -r "$PKGLUADIR/files/openfx/include" openfx-include
		patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/ofx-install-location.patch"
	]],
		{ SRC = src }
	)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- as Arch Linux; it refuses None
			"-DCMAKE_BUILD_TYPE=Release",
			"-DCMAKE_SKIP_INSTALL_RPATH=YES",
			"-DOCIO_INSTALL_EXT_PACKAGES=NONE",
			"-DOCIO_BUILD_APPS=ON",
			"-DOCIO_BUILD_PYTHON=ON",
			"-DOCIO_BUILD_TESTS=ON",
			"-DOCIO_BUILD_GPU_TESTS=OFF",
			"-DOCIO_BUILD_DOCS=OFF",
			"-DOCIO_BUILD_OPENFX=ON",
			"-Dopenfx_INCLUDE_DIR=" .. BUILD_DIR .. "/openfx-include",
			"-DOpenGL_GL_PREFERENCE=GLVND",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(tools_files)
		files.remove(python_files)
		files.remove(ofx_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "tools" then
		files.keep(tools_files)
	elseif sub == "python" then
		files.keep(python_files)
	elseif sub == "ofx" then
		files.keep(ofx_files)
	end
	zlicense(src .. "/LICENSE")
	if sub == "ofx" then
		zlicense("${pkgluadir}/files/openfx/LICENSE.md", "LICENSE.openfx")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's CPU tests (the C++ and Python suites).
		main = [[
			# One at a time: the variants for each instruction set use the same
			# temporary files.
			ctest --test-dir build --output-on-failure -j1
			test -e "$ROOT/usr/lib/libOpenColorIO.so.2.6"
			for lib in libyaml-cpp libpystring libminizip-ng libexpat; do
				readelf -d "$ROOT/usr/lib/libOpenColorIO.so.2.6" | grep -q "$lib"
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/OpenColorIO/OpenColorIO.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion OpenColorIO)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/OpenColorIO/OpenColorIOConfig.cmake"
		]],
		-- ociocheck validates the built-in ACES studio config.
		tools = [[
			export LD_LIBRARY_PATH="$PWD/build/src/OpenColorIO"
			"$ROOT/usr/bin/ociocheck" --iconfig ocio://studio-config-latest | grep -q 'Tests complete'
			readelf -d "$ROOT/usr/bin/ociobakelut" | grep -q 'liblcms2'
			readelf -d "$ROOT/usr/bin/ociodisplay" | grep -q 'libGLEW'
		]],
		-- The bundle where OFX hosts look, its binary in the spec's
		-- directory for this machine, exporting the OFX entry points.
		ofx = [[
			case "$(uname -m)" in
			x86_64) arch=Linux-x86-64 ;;
			*) arch="Linux-$(uname -m)" ;;
			esac
			b="$ROOT/usr/OFX/Plugins/OpenColorIO.ofx.bundle/Contents"
			test -f "$b/$arch/OpenColorIO.ofx"
			test -f "$b/Info.plist"
			test -f "$b/Resources/OpenColorIO.OCIOColorSpace.png"
			nm -D --defined-only "$b/$arch/OpenColorIO.ofx" | grep -qw OfxGetPlugin
			nm -D --defined-only "$b/$arch/OpenColorIO.ofx" | grep -qw OfxGetNumberOfPlugins
			readelf -d "$b/$arch/OpenColorIO.ofx" | grep -q 'libOpenColorIO'
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$PWD/build/src/OpenColorIO" PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
import PyOpenColorIO as ocio
assert ocio.__version__ == sys.argv[1], ocio.__version__
cfg = ocio.Config.CreateFromBuiltinConfig("cg-config-latest")
proc = cfg.getProcessor("sRGB - Texture", "ACEScg").getDefaultCPUProcessor()
r, g, b = proc.applyRGB([0.5, 0.5, 0.5])
assert 0.1 < r < 0.3, r
PY
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
