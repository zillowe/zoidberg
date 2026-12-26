local version = ZOI.VERSION or "3.4.19"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no signed release tarball; these are GitHub's archives
-- of the v3.4.19 tag and of the openexr-images commit upstream's tests read,
-- pinned by hash. Both hashes match Alpine Linux's APKBUILD (sha512). Arch
-- Linux builds 3.5 from git (no tarball hash published), which also needs
-- OpenJPH; the 3.4 series does not.
local sha512 =
	"4ae607e61b00a24d21387e91b9d437c4540f0a69292b7fad417f4977c8876f9e0ce96f1212ee09b2c1bf9dd0bba7c980edd147f44e3cc2fccf788cf40fa2fb68"
local images_commit = "e38ffb0790f62f05a6f083a6fa4cac150b3b7452"
local images_sha512 =
	"b038344145470acc8656bf528fad975877948483848cf5f6d3f1ba55da1c98710343fff0240e14fdd55ec8c4c32f27a31c4dea87526569e26cdbef86fc87da43"

-- As Arch Linux builds it (shared libraries on libdeflate and Imath, the
-- exr* tools and the Python bindings, built with pybind11), with the
-- system OpenJPH (@main/openjph, for the HTJ2K compression, as Arch
-- Linux's 3.5) instead of the copy upstream bundles in external/openjph.
-- patches/ has the upstream fix for CVE-2026-88384 that Alpine Linux applies
-- to 3.4.19 (the same sha512 as in its APKBUILD), and a fix for writing
-- from Python with pybind11 3.1. In main: @core/libjxl
-- is built without OpenEXR (Arch Linux's libjxl links it; if core/libjxl
-- turns it on, imath and openexr have to move to core).
-- Split as Fedora splits it: main (the libraries), dev (headers, .so links,
-- pkg-config and CMake files), tools (exrinfo, exrheader and the other
-- programs) and python (the OpenEXR module, Fedora's python3-openexr).

metadata({
	name = "openexr",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "High dynamic-range image file format library",
	website = "https://www.openexr.com/",
	git = "https://github.com/AcademySoftwareFoundation/openexr",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Contributors to the OpenEXR Project",
		website = "https://www.openexr.com/",
	},
	sub_packages = { "main", "dev", "tools", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = {
			"exr2aces",
			"exrenvmap",
			"exrheader",
			"exrinfo",
			"exrmakepreview",
			"exrmaketiled",
			"exrmanifest",
			"exrmetrics",
			"exrmultipart",
			"exrmultiview",
			"exrstdattr",
		},
		python = {},
	},
	sub_provides = {
		main = {
			"libIex-3_4.so",
			"libIlmThread-3_4.so",
			"libOpenEXR-3_4.so",
			"libOpenEXRCore-3_4.so",
			"libOpenEXRUtil-3_4.so",
		},
		dev = {},
		tools = {},
		python = {},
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
			libs = { "libOpenEXR-3_4.so.33", "libOpenEXRCore-3_4.so.33" },
			hints = { dnf = "openexr-libs", pacman = "openexr" },
		},
		tools = {
			commands = { "exrinfo", "exrheader" },
			hints = { dnf = "openexr", pacman = "openexr" },
		},
		python = {
			hints = { dnf = "python3-openexr", pacman = "openexr" },
		},
	},
	tags = { "c++", "library", "image", "hdr", "exr" },
	sources = {
		{
			url = "https://github.com/AcademySoftwareFoundation/openexr/archive/refs/tags/v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/AcademySoftwareFoundation/openexr-images/archive/" .. images_commit .. ".tar.gz",
			sha512 = images_sha512,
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
					"zoi:@main/imath:dev",
					"zoi:@core/libdeflate",
					"zoi:@main/openjph:dev",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- the Python bindings
					"zoi:@core/python",
					"zoi:@main/python/pybind11",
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
					"zoi:@main/imath",
					"zoi:@core/libdeflate",
					"zoi:@main/openjph",
				},
			},
			dev = {
				required = {
					"zoi:@main/imath:dev",
					"zoi:@core/libdeflate",
					"zoi:@main/openexr",
					"zoi:@main/openjph:dev",
				},
			},
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/imath",
					"zoi:@main/openexr",
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/imath",
					"zoi:@main/openexr",
					"zoi:@main/python/numpy",
				},
			},
		},
	},
	test = {
		required = {
			-- the Python bindings' tests
			"zoi:@core/python/pytest",
			"zoi:@main/python/numpy",
		},
	},
})

local src = "openexr-" .. version
local images = "openexr-images-" .. images_commit
local dev_files = {
	"usr/include",
	"usr/lib/libIex.so",
	"usr/lib/libIex-3_4.so",
	"usr/lib/libIlmThread.so",
	"usr/lib/libIlmThread-3_4.so",
	"usr/lib/libOpenEXR.so",
	"usr/lib/libOpenEXR-3_4.so",
	"usr/lib/libOpenEXRCore.so",
	"usr/lib/libOpenEXRCore-3_4.so",
	"usr/lib/libOpenEXRUtil.so",
	"usr/lib/libOpenEXRUtil-3_4.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- The test images go where upstream's tests look for them (as
		-- Alpine Linux does), so the sample image tests run offline.
		sh.run(
			[[
			mkdir -p build/src/test/bin
			cp -R "$IMAGES"/. build/src/test/bin/
		]],
			{ IMAGES = images }
		)
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_TESTING=ON",
			"-DOPENEXR_BUILD_PYTHON=ON",
			"-DOPENEXR_FORCE_INTERNAL_IMATH=OFF",
			"-DOPENEXR_FORCE_INTERNAL_DEFLATE=OFF",
			-- the system OpenJPH (found through its CMake package)
			"-DOPENEXR_FORCE_INTERNAL_OPENJPH=OFF",
			"-DOPENEXR_INSTALL_DOCS=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- Upstream installs the Python module where only its wheel build
	-- looks for it.
	sh.run([[
		rm -rf "$ROOT/usr/share/doc"
		site="$ROOT$(python3 -c 'import sysconfig; print(sysconfig.get_path("platlib"))')"
		mkdir -p "$site"
		mv "$ROOT"/usr/python/OpenEXR/* "$site/"
		rm -r "$ROOT/usr/python"
	]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/bin", "usr/lib/python3*" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "tools" then
		files.keep({ "usr/bin" })
	elseif sub == "python" then
		files.keep({ "usr/lib/python3*" })
	end

	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests with the sample images (and the Python
		-- bindings' tests), then the staged libraries.
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/libOpenEXR-3_4.so.33"
			test -e "$ROOT/usr/lib/libOpenEXRCore-3_4.so.33"
			readelf -d "$ROOT/usr/lib/libOpenEXRCore-3_4.so.33" | grep -q 'libdeflate'
			readelf -d "$ROOT/usr/lib/libOpenEXRCore-3_4.so.33" | grep -q 'NEEDED.*\[libopenjph\.so'
		]],
		dev = [[
			test -f "$ROOT/usr/include/OpenEXR/ImfRgbaFile.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion OpenEXR)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/OpenEXR/OpenEXRConfig.cmake"
		]],
		-- exrinfo reads one of the sample images with the just-built
		-- libraries.
		tools = [[
			export LD_LIBRARY_PATH="$(find "$PWD/build" -name 'lib*.so.33' -printf '%h\n' | sort -u | paste -sd:)"
			"$ROOT/usr/bin/exrinfo" "$IMAGES/ScanLines/Desk.exr" | grep -qi 'dataWindow'
			"$ROOT/usr/bin/exrheader" "$IMAGES/ScanLines/Desk.exr" | grep -q 'compression'
		]],
		-- The staged module reads a sample image's header.
		python = [[
			export LD_LIBRARY_PATH="$(find "$PWD/build" -name 'lib*.so.33' -printf '%h\n' | sort -u | paste -sd:)"
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c "import OpenEXR, sys; f = OpenEXR.File(sys.argv[1]); assert 'dataWindow' in f.header()" \
				"$IMAGES/ScanLines/Desk.exr"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version, IMAGES = images })
	end
	return true
end
