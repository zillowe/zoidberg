local version = ZOI.VERSION or "1.1.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.1.1 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512), which builds it on ggml 1.2.0 (@main/ggml). Arch Linux
-- builds the same tag from git. Upstream signs nothing.
local sha512 =
	"8baf194b077be0606f45fd1cda1c7ced49c74d37a937f6a408987ae0720702840ea25ca25cbeb6ed1ad58425309c6c217b682754ce9346c63a8698debaa86e2c"

-- llama.cpp, LLM inference in C/C++, as Arch Linux's llama-cpp builds it:
-- on the system's ggml (@main/ggml, whose CPU, BLAS and Vulkan backends it
-- uses at run time), with the examples, tools (llama-cli, llama-bench,
-- llama-quantize, llama-mtmd-cli, ...) and llama-server, HTTPS downloads
-- through OpenSSL. Release build (not upstream's "-dev" version), as Alpine
-- Linux. Left off: the server's embedded web chat (Arch Linux builds it
-- with npm from the network, and upstream's other option downloads a
-- prebuilt one: llama-server serves its API only) and Arch's systemd units
-- for llama-server (Arch Linux's own files). Upstream's tests download
-- models (Arch Linux builds without them); test() runs the staged programs
-- and library without a model. Models are not packaged.
--   main: the programs, libllama, libllama-common and libmtmd
--   dev:  the headers, .so links, pkg-config and CMake files (digiKam's
--         natural-language search builds with them)

metadata({
	name = "llama-cpp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "LLM inference in C/C++",
	website = "https://github.com/ggml-org/llama.cpp",
	git = "https://github.com/ggml-org/llama.cpp",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Georgi Gerganov and the llama.cpp authors",
		website = "https://github.com/ggml-org/llama.cpp",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"llama-cli",
			"llama-server",
			"llama-bench",
			"llama-quantize",
			"llama-mtmd-cli",
			"llama-perplexity",
			"llama-tokenize",
			"llama-gguf-split",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libllama.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- many programs on a large library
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
			commands = { "llama-cli" },
			hints = { dnf = "llama-cpp", pacman = "llama-cpp" },
		},
		dev = {
			hints = { dnf = "llama-cpp-devel" },
		},
	},
	tags = { "machine-learning", "llm", "inference", "c++", "library" },
	sources = {
		{
			url = "https://github.com/ggml-org/llama.cpp/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "llama.cpp-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@main/ggml:dev",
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
					"zoi:@core/openssl",
					"zoi:@main/ggml",
				},
				optional = {
					"zoi:@main/ggml:vulkan: GPU acceleration through Vulkan",
					"zoi:@main/ggml:blas: the BLAS backend (OpenBLAS)",
				},
			},
			dev = {
				required = {
					"zoi:@main/ggml:dev",
					"zoi:@main/llama-cpp",
				},
			},
		},
	},
})

-- Both a service of the system and one of the users.
service({
	units = {
		systemd = { "llama-server.service" },
	},
})

local src = "llama.cpp-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libllama.so",
	"usr/lib/libllama-common.so",
	"usr/lib/libmtmd.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DLLAMA_BUILD_APP=OFF",
			"-DLLAMA_BUILD_EXAMPLES=ON",
			"-DLLAMA_BUILD_SERVER=ON",
			"-DLLAMA_BUILD_TESTS=OFF",
			"-DLLAMA_BUILD_TOOLS=ON",
			"-DLLAMA_USE_SYSTEM_GGML=ON",
			-- No web chat: building it needs npm packages from the
			-- network, and the other way downloads a prebuilt one.
			"-DLLAMA_BUILD_UI=OFF",
			"-DLLAMA_USE_PREBUILT_UI=OFF",
			-- As Alpine Linux: a release, not a "-dev" build.
			"-DLLAMA_BUILD_IS_DEV=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end
	zlicense(src .. "/LICENSE")
end

local probe = [==[
#include <llama.h>
#include <stdio.h>
int main(void) {
	llama_backend_init();
	puts(llama_print_system_info());
	struct llama_model_params p = llama_model_default_params();
	p.n_gpu_layers = 0;
	/* No model: loading fails cleanly. */
	struct llama_model *m = llama_model_load_from_file("/nonexistent.gguf", p);
	llama_backend_free();
	return m == NULL ? 0 : 1;
}]==]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The programs start on the system's ggml; the library loads its
		-- backends and refuses a missing model.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			for p in llama-cli llama-server llama-bench llama-quantize llama-mtmd-cli; do
				test -x "$ROOT/usr/bin/$p"
			done
			"$ROOT/usr/bin/llama-server" --help 2>&1 | grep -q -- '--model'
			readelf -d "$ROOT/usr/lib/libllama.so.1" | grep -q 'libggml\.so'
			readelf -d "$ROOT/usr/lib/libllama-common.so.1" "$ROOT/usr/bin/llama-server" | grep -q 'libssl\.so'
			test ! -e "$ROOT/usr/lib/libggml.so"
			printf '%s\n' "$PROBE" > probe.c
			cc probe.c -I"$SRC/include" -L"$ROOT/usr/lib" -l:libllama.so.1 -o probe
			./probe
		]],
		dev = [[
			test -f "$ROOT/usr/include/llama.h"
			test -L "$ROOT/usr/lib/libllama.so"
			test -f "$ROOT/usr/lib/cmake/llama/llama-config.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion llama)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version, PROBE = probe })
	return true
end
