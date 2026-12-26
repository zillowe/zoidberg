local version = ZOI.VERSION or "0.18.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, and of the RapidJSON commit its
-- submodule pins (RapidJSON has had no release since 2016; OTIO needs its
-- HEAD), as Gentoo downloads them; both hashes match Gentoo's Manifest
-- (SHA512), RapidJSON's also Fedora's. Arch Linux builds the same tag and
-- submodule from git. Upstream signs nothing.
local sha512 =
	"136f06ad7f9604b60d0463475f4a177ad8b7a18bc2ac74e5580a3f51fa728fa31cdb6e917c681d170460f685f4d1ec497f5e9ae8ed9952a3525fb69536a9412a"
local rapidjson = "24b5e7a8b27f42fa16b96fc70aade9106cf7102f"
local rapidjson_sha512 =
	"50f8723414a6e63eadd45f97be5c44e9fff2d06216c8cc4df802f5bfc2a9416a039f2c69e9bb1882f7e756cd38a7097eea05cab76c739f45805dc41617140799"

-- OpenTimelineIO, the interchange format and API for editorial timelines,
-- as Arch Linux builds it: the C++ libraries (libopentime,
-- libopentimelineio) against the system Imath, with the pinned RapidJSON
-- built in, then the Python package (bindings through pybind11, the
-- adapters and the otio* tools) as a wheel. Kdenlive (@main/kde/kdenlive)
-- imports and exports OTIO timelines with the C++ library. The Python
-- package depends on python-aaf2 (@main/python/aaf2), as Arch Linux's,
-- for the AAF adapter plugin. Upstream's C++ tests are built and run in
-- test().
--   main:   libopentime and libopentimelineio
--   dev:    the headers, .so links and CMake packages
--   python: the opentimelineio Python package and the otio* tools

metadata({
	name = "opentimelineio",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Open Source API and interchange format for editorial timeline information",
	website = "https://opentimeline.io/",
	git = "https://github.com/AcademySoftwareFoundation/OpenTimelineIO",
	license = "Apache-2.0 AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Contributors to the OpenTimelineIO project",
		website = "https://opentimeline.io/",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		python = {
			"otioautogen_serialized_schema_docs",
			"otiocat",
			"otioconvert",
			"otiopluginfo",
			"otiostat",
			"otiotool",
		},
	},
	sub_provides = {
		main = { "libopentime.so", "libopentimelineio.so" },
		dev = {},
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
			libs = { "libopentimelineio.so.18" },
			hints = { pacman = "opentimelineio" },
		},
		python = {
			commands = { "otioconvert" },
			hints = { pacman = "opentimelineio" },
		},
	},
	tags = { "c++", "python", "library", "video", "editing", "timeline" },
	sources = {
		{
			url = "https://github.com/AcademySoftwareFoundation/OpenTimelineIO/archive/refs/tags/v"
				.. version
				.. ".tar.gz",
			name = "OpenTimelineIO-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/Tencent/rapidjson/archive/" .. rapidjson .. ".tar.gz",
			name = "rapidjson-" .. rapidjson .. ".tar.gz",
			sha512 = rapidjson_sha512,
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
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@main/imath:dev",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/imath:dev",
					"zoi:@main/opentimelineio",
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/python/aaf2",
				},
			},
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@main/python/aaf2",
		},
	},
})

local src = "OpenTimelineIO-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libopentime.so",
	"usr/lib/libopentimelineio.so",
	"usr/share/opentime",
	"usr/share/opentimelineio",
}
local python_files = { "usr/bin", "usr/lib/python3*" }

function build()
	once.run("built", function()
		sh.run(
			[[
			rm -rf "$SRC/src/deps/rapidjson"
			mv "rapidjson-$RJ" "$SRC/src/deps/rapidjson"
			# As Arch Linux: CMake comes from the system, not PyPI.
			sed -e '/cmake/d' -i "$SRC/pyproject.toml"
			# The system's pybind11, not the submodule (which the tarball
			# lacks), found where every directory sees its targets.
			sed -e 's/^set(DEPS_SUBMODULES pybind11)/set(DEPS_SUBMODULES)/' \
				-e '/^ *add_subdirectory(pybind11)/d' -i "$SRC/src/deps/CMakeLists.txt"
			sed -e 's/^add_subdirectory(src\/deps)/if(OTIO_PYTHON_INSTALL)\n    find_package(pybind11 CONFIG REQUIRED)\nendif()\n&/' \
				-i "$SRC/CMakeLists.txt"
			grep -q 'find_package(pybind11' "$SRC/CMakeLists.txt"
			! grep -q pybind11 "$SRC/src/deps/CMakeLists.txt"
		]],
			{ SRC = src, RJ = rapidjson }
		)
		cmake.configure(src, "build", {
			"-DOTIO_FIND_IMATH=ON",
			"-DOTIO_FIND_RAPIDJSON=OFF",
			"-DOTIO_AUTOMATIC_SUBMODULES=OFF",
			"-DOTIO_DEPENDENCIES_INSTALL=OFF",
			"-DOTIO_SHARED_LIBS=ON",
			"-DOTIO_CXX_INSTALL=ON",
			"-DOTIO_PYTHON_INSTALL=OFF",
			"-DBUILD_TESTING=ON",
		})
		cmake.build("build")
		-- The Python package; as Arch Linux, Imath's headers by their own
		-- directory too (the wheel's build system expects them there). The
		-- wheel's own CMake run needs the options for system libraries again.
		sh.run([[export CXXFLAGS="$CXXFLAGS -I/usr/include/Imath"; export CMAKE_ARGS="-DOTIO_FIND_IMATH=ON -DOTIO_AUTOMATIC_SUBMODULES=OFF"; cd "$SRC" && python -m build --wheel --no-isolation]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	python.install(src)
	sh.run([[rm -rf "$ROOT/build"]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "python" then
		files.keep(python_files)
	end
	zlicense(src .. "/LICENSE.txt")
	zlicense(src .. "/src/deps/rapidjson/license.txt", "rapidjson-license.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's C++ tests, then the staged libraries.
		main = [[
			ctest --test-dir build --output-on-failure -E 'py_' -j"$(nproc)"
			test -e "$ROOT/usr/lib/libopentimelineio.so.18"
			# Every symbol is found. It only uses the inline part of
			# libopentime, so --as-needed leaves that library out.
			LD_LIBRARY_PATH="$ROOT/usr/lib" ldd -r "$ROOT/usr/lib/libopentimelineio.so.18" > otio.ldd 2>&1
			cat otio.ldd
			if grep -E 'undefined symbol|not found' otio.ldd; then exit 1; fi
		]],
		dev = [[
			test -f "$ROOT/usr/include/opentimelineio/timeline.h"
			test -f "$ROOT/usr/include/opentime/rationalTime.h"
			find "$ROOT/usr" -name 'OpenTimelineIOConfig.cmake' | grep -q .
		]],
		-- The staged package builds a timeline and writes it as OTIO JSON;
		-- otiocat reads it back.
		python = [=[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			export PYTHONPATH="$site"
			python3 - "$VER" <<'PY'
import sys
import opentimelineio as otio
assert otio.__version__ == sys.argv[1], otio.__version__
tl = otio.schema.Timeline(name="zoi")
track = otio.schema.Track()
tl.tracks.append(track)
track.append(otio.schema.Clip(name="c", source_range=otio.opentime.TimeRange(
    otio.opentime.RationalTime(0, 24), otio.opentime.RationalTime(48, 24))))
otio.adapters.write_to_file(tl, "zoi.otio")
assert otio.adapters.read_from_file("zoi.otio").duration().value == 48
PY
			"$ROOT/usr/bin/otiocat" zoi.otio | grep -q '"zoi"'
		]=],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
