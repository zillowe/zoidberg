local version = ZOI.VERSION or "1.32.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.32.0 tag (upstream publishes no tarball of its
-- own and signs nothing); the sha256 matches FreeBSD's distinfo for
-- misc/onnxruntime and conda-forge's onnxruntime recipe, which download the
-- same archive. Arch Linux builds the tag from git.
local sha256 = "8bb6dde72d89509b8c014a440bf113505d86af99e8f143da3de1a3feb8132561"

-- ONNX Runtime, Microsoft's inference engine for ONNX models, built for the
-- CPU as Arch Linux's onnxruntime-cpu and python-onnxruntime-cpu are (the
-- shared library with its C and C++ API, and the Python module from the same
-- build), but on the system's libraries the way Fedora's and Debian's
-- packages build it: ONNX (@main/onnx), protobuf (lite, ONNX Runtime's
-- default and Arch Linux's choice, matching @main/onnx), Abseil, RE2,
-- FlatBuffers, cpuinfo, Eigen, Boost.MP11, date, GSL, SafeInt, DLPack,
-- nlohmann-json and pybind11. CMake's FetchContent finds each of them
-- (FETCHCONTENT_TRY_FIND_PACKAGE_MODE=ALWAYS, as Arch Linux configures it)
-- and is forbidden to download anything (FETCHCONTENT_FULLY_DISCONNECTED);
-- patches/0001 covers the few places that would still take the pinned
-- copies. Upstream patches its bundled Eigen for SSE2's int64 compare
-- (cmake/external/eigen.cmake, sse2-pcmp-lt-int64-sign.patch, Eigen MR
-- 2831); FetchContent skips that PATCH_COMMAND for the system Eigen, so
-- @main/eigen carries the same patch (wrong Clip and Sign results on int64
-- tensors on x86-64 without it). The FlatBuffers schemas' generated code is regenerated with the
-- system flatc, as Fedora does: the shipped code only compiles against
-- FlatBuffers 23.5.26. Firefox's local machine learning, PipeWire's ONNX
-- filter and GStreamer's onnx element use it.
-- Left off:
--   * CUDA, TensorRT, ROCm/MIGraphX, oneDNN and the other GPU and vendor
--     execution providers: their SDKs are not free software or not packaged
--     (Arch Linux's -cuda/-rocm variants).
--   * OpenVINO: OpenVINO is not packaged, and is a large build of its own
--     (Fedora builds it as a separate variant).
--   * XNNPACK: it needs XNNPACK, pthreadpool, FXdiv, FP16 and psimd, none of
--     which has releases, at the snapshots onnxruntime pins (Debian carries
--     a large patch to build with its older XNNPACK); Arch Linux and Fedora
--     leave it off too. The CPU provider (MLAS) is used.
--   * Training (Arch Linux builds it): it needs TensorBoard's sources and
--     cxxopts; Fedora and Debian leave it off.
--   * Telemetry (1DS): off, as upstream's default; set explicitly.
--   * Upstream's unit tests: they need ONNX's test models and take hours;
--     neither Arch Linux nor Debian runs them. test() runs a model through
--     the C API and the Python module.
-- Split into main (libonnxruntime.so.1 and the providers' shared helper),
-- dev (headers, .so link, pkg-config and CMake files) and python (the
-- onnxruntime module, its copies of the libraries replaced by links to
-- main's, as Debian and Alpine Linux do).

metadata({
	name = "onnxruntime",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cross-platform, high performance inference engine for ONNX machine learning models",
	website = "https://onnxruntime.ai/",
	git = "https://github.com/microsoft/onnxruntime",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Microsoft Corporation",
		website = "https://onnxruntime.ai/",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		python = {},
	},
	sub_provides = {
		main = { "libonnxruntime.so", "libonnxruntime_providers_shared.so" },
		dev = {},
		python = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	ci = {
		tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" },
		timeout = "5h",
	},
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libonnxruntime.so.1" },
			hints = { dnf = "onnxruntime", pacman = "onnxruntime-cpu", apt = "libonnxruntime1.32" },
		},
		python = {
			hints = { dnf = "python3-onnxruntime", pacman = "python-onnxruntime-cpu", apt = "python3-onnxruntime" },
		},
	},
	tags = { "c++", "python", "library", "machine-learning", "inference" },
	sources = {
		{
			url = "https://github.com/microsoft/onnxruntime/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "onnxruntime-" .. version .. ".tar.gz",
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
					"zoi:@core/nlohmann-json",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/packaging",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@main/abseil-cpp:dev",
					"zoi:@main/boost:dev",
					"zoi:@main/chrono-date:dev",
					"zoi:@main/cpuinfo",
					"zoi:@main/dlpack",
					"zoi:@main/eigen",
					"zoi:@main/flatbuffers",
					"zoi:@main/flatbuffers:dev",
					"zoi:@main/microsoft-gsl",
					"zoi:@main/onnx:dev",
					"zoi:@main/protobuf:dev",
					"zoi:@main/python/numpy",
					"zoi:@main/python/pybind11",
					"zoi:@main/re2:dev",
					"zoi:@main/safeint",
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
					"zoi:@main/cpuinfo",
					"zoi:@main/flatbuffers",
					"zoi:@main/onnx",
					"zoi:@main/protobuf",
					"zoi:@main/re2",
				},
			},
			dev = {
				required = {
					"zoi:@main/onnxruntime",
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@core/python/packaging",
					"zoi:@main/flatbuffers:python",
					"zoi:@main/onnxruntime",
					"zoi:@main/python/numpy",
					"zoi:@main/python/protobuf",
				},
				optional = {
					"zoi:@main/onnx:python: for the quantization and model tools (onnxruntime.quantization, onnxruntime.tools)",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@main/python/protobuf",
			"zoi:@core/pkgconf",
			"zoi:@main/onnx:python",
		},
	},
})

local src = "onnxruntime-" .. version
local python_files = { "usr/lib/python*" }
local dev_files = {
	"usr/include",
	"usr/lib/libonnxruntime.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-use-system-dependencies.patch"
			# The generated FlatBuffers code (C++ and the Python tools') from
			# the system flatc, as Fedora regenerates it.
			cd "$SRC"
			python3 onnxruntime/core/flatbuffers/schema/compile_schema.py --flatc /usr/bin/flatc
			python3 onnxruntime/lora/adapter_format/compile_schema.py --flatc /usr/bin/flatc
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's options for onnxruntime-cpu (training aside, see
		-- above), the system libraries as described above, and Arch Linux's
		-- -Wno-template-body for GCC 16 with this Abseil. A release build
		-- (NDEBUG, which the build type None does not set): otherwise the
		-- operators of ONNX Runtime count as ONNX's own in the system
		-- libonnx, whose check of their number then refuses every model.
		cmake.configure(src .. "/cmake", "build", {
			"--compile-no-warning-as-error",
			"-Wno-dev",
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
			"-DCMAKE_CXX_STANDARD=20",
			"-DCMAKE_CXX_FLAGS_INIT=-Wno-template-body",
			"-DCMAKE_C_FLAGS_NONE=-DNDEBUG",
			"-DCMAKE_CXX_FLAGS_NONE=-DNDEBUG",
			"-DBUILD_TESTING=OFF",
			"-DFETCHCONTENT_FULLY_DISCONNECTED=ON",
			"-DFETCHCONTENT_TRY_FIND_PACKAGE_MODE=ALWAYS",
			"-DONNX_CUSTOM_PROTOC_EXECUTABLE=/usr/bin/protoc",
			"-Donnxruntime_BUILD_SHARED_LIB=ON",
			"-Donnxruntime_BUILD_UNIT_TESTS=OFF",
			"-Donnxruntime_BUILD_BENCHMARKS=OFF",
			"-Donnxruntime_ENABLE_PYTHON=ON",
			"-Donnxruntime_ENABLE_DLPACK=ON",
			"-Donnxruntime_ENABLE_CPUINFO=ON",
			"-Donnxruntime_ENABLE_TRAINING=OFF",
			"-Donnxruntime_DISABLE_ABSEIL=OFF",
			"-Donnxruntime_USE_FULL_PROTOBUF=OFF",
			"-Donnxruntime_USE_TELEMETRY=OFF",
			"-Donnxruntime_USE_XNNPACK=OFF",
			"-Donnxruntime_USE_KLEIDIAI=OFF",
		})
		cmake.build("build")
		-- The Python module, as Arch Linux and Fedora build it: the build
		-- tree's onnxruntime package (the compiled module and the libraries)
		-- copied over the source tree's, then upstream's setup.py.
		sh.run(
			[[
			cp -r build/onnxruntime/. "$SRC/onnxruntime/"
			cd "$SRC"
			python -m build --wheel --no-isolation --skip-dependency-check
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "python" then
		-- The wheel carries copies of libonnxruntime and the providers'
		-- helper; link them to main's in /usr/lib instead (four levels up
		-- from site-packages/onnxruntime/capi).
		sh.run(
			[[
			cd "$SRC"
			python -m installer --destdir="$ROOT" dist/*.whl
			capi="$(find "$ROOT/usr/lib" -path '*/site-packages/onnxruntime/capi' -type d)"
			test -n "$capi"
			for f in "$capi"/libonnxruntime.so* "$capi"/libonnxruntime_providers_shared.so; do
				[ -e "$f" ] || continue
				rm "$f"
				ln -s "../../../../$(basename "$f")" "$f"
			done
			test -f "$capi"/onnxruntime_pybind11_state*.so
		]],
			{ SRC = src }
		)
	else
		cmake.install("build")
		if sub == "main" then
			files.remove(dev_files)
			zdoc(src .. "/README.md")
			zdoc(src .. "/ThirdPartyNotices.txt")
		elseif sub == "dev" then
			files.keep(dev_files)
		end
	end

	zlicense(src .. "/LICENSE")
end

-- y = Relu(x) + Relu(x), written in ONNX's text format and saved with the
-- onnx module (a test dependency).
local model = [[
import sys
import onnx
import onnx.parser
m = onnx.parser.parse_model("""
<ir_version: 10, opset_import: ["" : 21]>
g (float[N] x) => (float[N] y) { r = Relu(x)
 y = Add(r, r) }
""")
onnx.checker.check_model(m)
onnx.save(m, sys.argv[1])
]]

local capi_program = [==[
#include <onnxruntime_c_api.h>
#include <stdio.h>
static const OrtApi *api;
#define CHECK(x) do { OrtStatus *s_ = (x); if (s_) { fprintf(stderr, "%s\n", api->GetErrorMessage(s_)); return 1; } } while (0)
int main(int argc, char **argv)
{
	(void)argc;
	api = OrtGetApiBase()->GetApi(ORT_API_VERSION);
	if (!api)
		return 1;
	OrtEnv *env;
	OrtSessionOptions *opts;
	OrtSession *sess;
	OrtMemoryInfo *mi;
	OrtValue *in = NULL, *out = NULL;
	float x[3] = { -1.0f, 2.0f, -3.0f }, *y;
	int64_t shape[1] = { 3 };
	const char *in_names[] = { "x" }, *out_names[] = { "y" };
	CHECK(api->CreateEnv(ORT_LOGGING_LEVEL_WARNING, "zoi", &env));
	CHECK(api->CreateSessionOptions(&opts));
	CHECK(api->CreateSession(env, argv[1], opts, &sess));
	CHECK(api->CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault, &mi));
	CHECK(api->CreateTensorWithDataAsOrtValue(mi, x, sizeof x, shape, 1, ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT, &in));
	CHECK(api->Run(sess, NULL, in_names, (const OrtValue *const *)&in, 1, out_names, 1, &out));
	CHECK(api->GetTensorMutableData(out, (void **)&y));
	if (y[0] != 0.0f || y[1] != 4.0f || y[2] != 0.0f)
		return 2;
	api->ReleaseValue(out);
	api->ReleaseValue(in);
	api->ReleaseMemoryInfo(mi);
	api->ReleaseSession(sess);
	api->ReleaseSessionOptions(opts);
	api->ReleaseEnv(env);
	printf("%s\n", OrtGetApiBase()->GetVersionString());
	return 0;
}]==]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A model runs through the C API of the staged library (headers
		-- from the source tree: they are dev's).
		main = [=[
			t="$(mktemp -d)"
			python3 -c "$MODEL" "$t/m.onnx"
			printf '%s\n' "$PROGRAM" > "$t/t.c"
			gcc -std=c11 -I"$SRC/include/onnxruntime/core/session" "$t/t.c" -o "$t/t" "$ROOT"/usr/lib/libonnxruntime.so.1
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$t/t" "$t/m.onnx" | grep -qx "$VER"
			rm -r "$t"
		]=],
		dev = [[
			test -f "$ROOT/usr/include/onnxruntime/onnxruntime_c_api.h"
			test -f "$ROOT/usr/include/onnxruntime/onnxruntime_cxx_api.h"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists libonnxruntime
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libonnxruntime)" = "$VER"
			ls "$ROOT"/usr/lib/cmake/onnxruntime/*.cmake >/dev/null
		]],
		-- The staged module runs the same model with NumPy on the CPU
		-- provider, through main's library (installed as a dependency).
		python = [=[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			t="$(mktemp -d)"
			python3 -c "$MODEL" "$t/m.onnx"
			PYTHONPATH="$site" python3 - "$VER" "$t/m.onnx" <<'PY'
import sys
import numpy as np
import onnxruntime as ort
assert ort.__version__ == sys.argv[1], ort.__version__
assert "CPUExecutionProvider" in ort.get_available_providers()
s = ort.InferenceSession(sys.argv[2], providers=["CPUExecutionProvider"])
(y,) = s.run(None, {"x": np.array([-1.0, 2.0, -3.0], dtype=np.float32)})
assert y.tolist() == [0.0, 4.0, 0.0], y
PY
			rm -r "$t"
		]=],
	}
	sh.run(checks[sub], { SRC = src, VER = version, MODEL = model, PROGRAM = capi_program })
	return true
end
