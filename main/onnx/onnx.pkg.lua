local version = ZOI.VERSION or "1.23.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- PyPI's sdist, upstream's release tarball (the C++ and Python sources,
-- CMake files and tests); the sha256 is the one PyPI publishes for it.
-- Upstream signs nothing. 1.23.2 is the ONNX that ONNX Runtime 1.32.0
-- (@main/onnxruntime) pins (cmake/deps.txt) and patches: a newer ONNX
-- brings operator sets ONNX Runtime has not caught up with, so this
-- follows onnxruntime's pin rather than ONNX's latest release.
local sha256 = "008cb0467b2bbee41448acc7da8b6f4e704624cb0d327a2d5adafc7ce19bc5b8"

-- ONNX, the Open Neural Network Exchange format: its C++ library (the
-- protobuf messages, operator schemas, checker, shape inference, parser
-- and version converter) and the onnx Python module, as Arch Linux's onnx
-- and python-onnx build them from one tree. The C++ libraries are built
-- the way ONNX Runtime links them, as Debian's libonnx: shared, on the
-- system protobuf's lite runtime (ONNX Runtime's default, so the onnx
-- Python module and onnxruntime never register the same descriptors in
-- one process), with static operator registration. Patches (patches/):
--   0001: the patch ONNX Runtime 1.32.0 applies to this ONNX (Arch Linux
--         applies it to the copy it builds into onnxruntime)
--   0002: libonnx links libonnx_proto instead of a second copy of it,
--         exports its internals (Debian) and is versioned (Fedora)
-- The Python module is built as upstream's wheel is (the extension links
-- a static ONNX of its own and the full protobuf runtime; upstream refuses
-- a shared libonnx for it) with scikit-build-core and the system nanobind,
-- as Arch Linux builds it. Nothing is downloaded: the system protoc and
-- protobuf are found.
-- Split into main (libonnx and libonnx_proto), dev (headers, .so links
-- and the CMake package) and python (the onnx module and its
-- check-model, check-node and backend-test-tools commands).

metadata({
	name = "onnx",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Open Neural Network Exchange: an open standard for machine learning interoperability",
	website = "https://onnx.ai/",
	git = "https://github.com/onnx/onnx",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The ONNX Project Contributors",
		website = "https://onnx.ai/",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		python = { "backend-test-tools", "check-model", "check-node" },
	},
	sub_provides = {
		main = { "libonnx.so", "libonnx_proto.so" },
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
			hints = { dnf = "onnx-libs", pacman = "onnx", apt = "libonnx1t64" },
		},
		python = {
			commands = { "check-model" },
			hints = { dnf = "python3-onnx", pacman = "python-onnx", apt = "python3-onnx" },
		},
	},
	tags = { "c++", "python", "library", "machine-learning", "protobuf" },
	sources = {
		{
			url = "https://files.pythonhosted.org/packages/source/o/onnx/onnx-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@main/abseil-cpp:dev",
					"zoi:@main/protobuf:dev",
					"zoi:@main/python/nanobind",
					"zoi:@main/python/numpy",
					"zoi:@main/python/protobuf",
					"zoi:@main/python/scikit-build-core",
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
					"zoi:@main/abseil-cpp",
					"zoi:@main/protobuf",
				},
			},
			dev = {
				required = {
					"zoi:@main/onnx",
					"zoi:@main/protobuf:dev",
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@core/python/typing-extensions",
					"zoi:@main/abseil-cpp",
					"zoi:@main/protobuf",
					"zoi:@main/python/ml-dtypes",
					"zoi:@main/python/numpy",
					"zoi:@main/python/protobuf",
				},
				optional = {
					"zoi:@main/python/pillow: for the reference implementation's image operators",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python/typing-extensions",
			"zoi:@core/pkgconf",
			"zoi:@core/python/pytest",
			"zoi:@main/python/ml-dtypes",
		},
	},
})

local src = "onnx-" .. version
local python_files = { "usr/bin", "usr/lib/python*" }
local dev_files = {
	"usr/include",
	"usr/lib/libonnx.so",
	"usr/lib/libonnx_proto.so",
	"usr/lib/cmake",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- The C++ libraries, as Debian's libonnx (Arch Linux's shared
		-- libonnx keeps the full runtime and hidden symbols, which ONNX
		-- Runtime cannot link).
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DCMAKE_SKIP_RPATH=ON",
			"-DFETCHCONTENT_FULLY_DISCONNECTED=ON",
			"-DONNX_BUILD_PYTHON=OFF",
			"-DONNX_BUILD_TESTS=OFF",
			"-DONNX_GEN_PB_TYPE_STUBS=OFF",
			"-DONNX_ML=ON",
			"-DONNX_USE_LITE_PROTO=ON",
			"-DONNX_USE_PROTOBUF_SHARED_LIBS=ON",
			"-Wno-dev",
		})
		cmake.build("build")
		-- The Python module, as Arch Linux builds it. The build-system pins
		-- protobuf==6.31.1, which only matters for downloads: the system
		-- protobuf (protoc 37 and its Python runtime 7.37) is used.
		sh.run(
			[[
			cd "$SRC"
			SKBUILD_CMAKE_ARGS="-DCMAKE_SKIP_RPATH=ON;-DFETCHCONTENT_FULLY_DISCONNECTED=ON;-DONNX_ML=ON;-DONNX_USE_PROTOBUF_SHARED_LIBS=ON" \
				python -m build --wheel --no-isolation --skip-dependency-check
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "python" then
		sh.run([[cd "$SRC" && python -m installer --destdir="$ROOT" dist/*.whl]], { SRC = src })
	else
		cmake.install("build")
		-- The header install copies the build tree's layout, leaving empty
		-- directories behind (as Arch Linux removes them).
		sh.run([[find "$ROOT/usr/include" -type d -empty -delete]])
		if sub == "main" then
			files.remove(dev_files)
			zdoc(src .. "/README.md")
		elseif sub == "dev" then
			files.keep(dev_files)
		end
	end

	zlicense(src .. "/LICENSE")
end

local program = [==[
#include "onnx/checker.h"
#include "onnx/defs/parser.h"
#include "onnx/defs/schema.h"
#include "onnx/shape_inference/implementation.h"
int main()
{
	onnx::ModelProto m;
	auto st = onnx::OnnxParser::Parse(m, R"(
		<ir_version: 10, opset_import: ["" : 21]>
		g (float[N, 3] x) => (float[N, 3] y) { r = Relu(x) y = Add(r, x) })");
	if (!st.IsOK())
		return 1;
	onnx::checker::check_model(m);
	onnx::shape_inference::InferShapes(m);
	if (!onnx::OpSchemaRegistry::Schema("GroupNormalization", 18) ||
	    onnx::OpSchemaRegistry::Schema("GroupNormalization", 18)->Deprecated())
		return 2;
	const auto &t = m.graph().node(0).output(0);
	for (const auto &v : m.graph().value_info())
		if (v.name() == t && v.type().tensor_type().shape().dim_size() == 2)
			return 0;
	return 3;
}]==]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A model parsed from ONNX's text format passes the checker and
		-- shape inference, through the staged libraries (headers from the
		-- source and build trees: they are dev's); ONNX Runtime's patch is
		-- in (GroupNormalization-18 is not deprecated).
		main = [=[
			t="$(mktemp -d)"
			printf '%s\n' "$PROGRAM" > "$t/t.cpp"
			g++ -std=c++17 -DONNX_NAMESPACE=onnx -DONNX_ML=1 -DONNX_USE_LITE_PROTO=1 \
				-I"$SRC" -Ibuild "$t/t.cpp" -o "$t/t" \
				"$ROOT"/usr/lib/libonnx.so.* "$ROOT"/usr/lib/libonnx_proto.so.* \
				$(pkg-config --cflags --libs protobuf-lite)
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$t/t"
			rm -r "$t"
		]=],
		dev = [[
			test -f "$ROOT/usr/include/onnx/onnx-ml.pb.h"
			test -f "$ROOT/usr/include/onnx/defs/schema.h"
			test -f "$ROOT/usr/lib/cmake/ONNX/ONNXConfig.cmake"
			grep -q "ONNX_USE_LITE_PROTO=1" "$ROOT"/usr/lib/cmake/ONNX/ONNXTargets.cmake
		]],
		-- Upstream's tests for the checker, parser, helpers, serialization
		-- and shape inference, against the staged module.
		python = [=[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			export PYTHONPATH="$site"
			test "$(python3 -c 'import onnx; print(onnx.__version__)')" = "$VER"
			"$ROOT/usr/bin/check-model" --help >/dev/null
			tests="$PWD/$SRC/tests/python"
			t="$(mktemp -d)"
			cd "$t"
			python3 -m pytest -p no:cacheprovider -q \
				"$tests/basic_test.py" "$tests/checker_test.py" "$tests/helper_test.py" \
				"$tests/parser_test.py" "$tests/shape_inference_test.py"
			cd - >/dev/null
			rm -r "$t"
		]=],
	}
	sh.run(checks[sub], { SRC = src, VER = version, PROGRAM = program })
	return true
end
