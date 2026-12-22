local version = ZOI.VERSION or "1.9.6"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.9.6 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512), which builds it on ggml 1.2.0 (@main/ggml). Arch
-- Linux builds 1.9.5 from git. Upstream signs nothing.
local sha512 =
	"2576b6233eb7486ac87f56a267a9ecbf45f16e9eb037d77465f85ad5bdf0f85c350dce8e510e1260b562f5bd04c8dc4dc671ac5b3a2065f9213fcc27b1e302d8"

-- whisper.cpp, OpenAI's Whisper speech recognition in C/C++ (and, since
-- 1.9.6, NVIDIA's Parakeet models through libparakeet), as Arch Linux's
-- whisper-cpp builds it: on the system's ggml (@main/ggml, whose CPU,
-- BLAS and Vulkan backends it uses at run time), with FFmpeg decoding audio
-- for the programs, the whisper-cli, whisper-bench, whisper-server,
-- whisper-quantize and whisper-vad-speech-segments programs (and
-- parakeet-cli, parakeet-quantize). Release build (not upstream's "-dev"
-- version), as Alpine Linux. Left off as in Arch Linux: the SDL2 programs
-- (stream, command, talk-llama) and upstream's tests (they download
-- models). Models are not packaged: users download them
-- (huggingface.co/ggerganov/whisper.cpp). test() runs the staged programs
-- and library without a model.
--   main: the programs, libwhisper and libparakeet
--   dev:  the headers, .so links, pkg-config and CMake files

metadata({
	name = "whisper-cpp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Port of OpenAI's Whisper model in C/C++",
	website = "https://github.com/ggml-org/whisper.cpp",
	git = "https://github.com/ggml-org/whisper.cpp",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Georgi Gerganov and the whisper.cpp authors",
		website = "https://github.com/ggml-org/whisper.cpp",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"whisper-cli",
			"whisper-bench",
			"whisper-server",
			"whisper-quantize",
			"whisper-vad-speech-segments",
			"parakeet-cli",
			"parakeet-quantize",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libwhisper.so" },
		dev = {},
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
			commands = { "whisper-cli" },
			hints = { dnf = "whisper-cpp", pacman = "whisper-cpp" },
		},
		dev = {
			hints = { dnf = "whisper-cpp-devel", apt = "libwhisper-dev" },
		},
	},
	tags = { "speech", "speech-recognition", "machine-learning", "c++", "library" },
	sources = {
		{
			url = "https://github.com/ggml-org/whisper.cpp/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "whisper.cpp-" .. version .. ".tar.gz",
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
					"zoi:@core/ninja",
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
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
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
					"zoi:@main/whisper-cpp",
				},
			},
		},
	},
})

local src = "whisper.cpp-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libwhisper.so",
	"usr/lib/libparakeet.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DWHISPER_COMMON_FFMPEG=ON",
			"-DWHISPER_BUILD_EXAMPLES=ON",
			"-DWHISPER_BUILD_SERVER=ON",
			"-DWHISPER_BUILD_TESTS=OFF",
			"-DWHISPER_USE_SYSTEM_GGML=ON",
			-- As Alpine Linux: a release, not a "-dev" build.
			"-DWHISPER_BUILD_IS_DEV=OFF",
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
#include <whisper.h>
#include <stdio.h>
int main(void) {
	puts(whisper_print_system_info());
	struct whisper_context_params p = whisper_context_default_params();
	p.use_gpu = 0;
	/* No model: loading fails cleanly. */
	return whisper_init_from_file_with_params("/nonexistent.bin", p) == NULL ? 0 : 1;
}]==]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The programs start and link the system's ggml and FFmpeg; the
		-- library loads ggml's backends and refuses a missing model.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			for p in whisper-cli whisper-bench whisper-server whisper-quantize whisper-vad-speech-segments parakeet-cli; do
				test -x "$ROOT/usr/bin/$p"
			done
			"$ROOT/usr/bin/whisper-cli" --help 2>&1 | grep -q -- '--model'
			readelf -d "$ROOT/usr/bin/whisper-cli" | grep -q 'libavformat\.so'
			readelf -d "$ROOT/usr/lib/libwhisper.so.1" | grep -q 'libggml\.so'
			ls "$ROOT"/usr/lib/libparakeet.so.* >/dev/null
			test ! -e "$ROOT/usr/lib/libggml.so"
			printf '%s\n' "$PROBE" > probe.c
			cc probe.c -I"$SRC/include" -L"$ROOT/usr/lib" -l:libwhisper.so.1 -o probe
			./probe
		]],
		dev = [[
			test -f "$ROOT/usr/include/whisper.h"
			test -L "$ROOT/usr/lib/libwhisper.so"
			test -f "$ROOT/usr/lib/cmake/whisper/whisper-config.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion whisper)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version, PROBE = probe })
	return true
end
