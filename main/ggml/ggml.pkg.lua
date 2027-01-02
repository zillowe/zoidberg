local version = ZOI.VERSION or "1.4.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, hashed from a download: no
-- distribution publishes a hash of it. Arch Linux builds the same tag from
-- git. Upstream signs nothing.
local sha512 =
	"f2be170ff6924df3e9f284e01bbabedcc925c469ff1bf90144f0fb39aa48ed08cacb5912d5558aabb61ac3f954d1d4fe03ce84cf81dee679b15f6514286ff08b"

-- ggml, the tensor library under whisper.cpp and llama.cpp, shared by both
-- as Arch Linux's ggml pkgbase builds it: backends as modules loaded at run
-- time from /usr/lib/ggml (GGML_BACKEND_DL), the CPU backend built for
-- every CPU level of the architecture (GGML_CPU_ALL_VARIANTS, the best one
-- picked at run time), with OpenMP; and Arch's BLAS (OpenBLAS,
-- @main/openblas) and Vulkan backends. The Vulkan backend compiles its shaders
-- at run time, here with @core/shaderc (patches/) instead of a copy that
-- upstream's build downloads. Release build type, as Arch Linux
-- (which also builds without the distribution's compiler flags). Left off:
-- the CUDA, HIP, SYCL and OpenVINO backends (Arch's ggml-cuda, ggml-hip,
-- ggml-sycl, ggml-openvino), whose toolkits are not in main. Upstream's
-- tests are not built with GGML_BACKEND_DL (Alpine Linux); test() loads the
-- staged backends.
--   main:   libggml, libggml-base and the CPU backends [ggml-cpu]
--   blas:   the BLAS backend (OpenBLAS)
--   vulkan: the Vulkan backend (GPUs through a Vulkan driver, such as
--           Mesa's)
--   dev:    the headers, .so links, pkg-config and CMake files

metadata({
	name = "ggml",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tensor library for machine learning",
	website = "https://github.com/ggml-org/ggml",
	git = "https://github.com/ggml-org/ggml",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Georgi Gerganov and the ggml authors",
		website = "https://ggml.ai/",
	},
	sub_packages = { "main", "blas", "vulkan", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		blas = {},
		vulkan = {},
		dev = {},
	},
	sub_provides = {
		main = { "libggml.so", "ggml-cpu" },
		blas = {},
		vulkan = {},
		dev = {},
	},
	-- The backends are modules ggml loads, not libraries to link.
	provides_exclude = { "^so:libggml-(cpu|blas|vulkan).*$" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- every CPU variant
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
			hints = { pacman = "ggml", apt = "libggml0" },
		},
		blas = {
			hints = { pacman = "ggml-blas" },
		},
		vulkan = {
			hints = { pacman = "ggml-vulkan" },
		},
		dev = {
			hints = { apt = "libggml-dev" },
		},
	},
	tags = { "c", "c++", "library", "machine-learning", "tensor", "vulkan" },
	sources = {
		{
			url = "https://github.com/ggml-org/ggml/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "ggml-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/shaderc",
					"zoi:@core/spirv-headers",
					"zoi:@core/vulkan-headers",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@main/openblas",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@main/ggml:blas: the BLAS backend",
					"zoi:@main/ggml:vulkan: the Vulkan backend",
				},
			},
			blas = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/ggml",
					"zoi:@main/openblas",
				},
			},
			vulkan = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/shaderc",
					"zoi:@core/vulkan-icd-loader",
					"zoi:@main/ggml",
				},
			},
			dev = {
				required = {
					"zoi:@main/ggml",
				},
			},
		},
	},
})

local src = "ggml-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libggml.so",
	"usr/lib/libggml-base.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}
local blas_files = { "usr/lib/ggml/libggml-blas.so" }
local vulkan_files = { "usr/lib/ggml/libggml-vulkan.so" }

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-vulkan-use-the-system-s-shaderc.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			-- As Arch Linux.
			"-DCMAKE_BUILD_TYPE=Release",
			"-DGGML_BACKEND_DL=ON",
			"-DGGML_BACKEND_DIR=/usr/lib/ggml",
			"-DGGML_BLAS=ON",
			"-DGGML_BLAS_VENDOR=OpenBLAS",
			"-DGGML_CPU_ALL_VARIANTS=ON",
			"-DGGML_VULKAN=ON",
			-- Implied by the CPU variants; reproducible whatever builds it.
			"-DGGML_NATIVE=OFF",
			"-DGGML_CCACHE=OFF",
			"-DGGML_BUILD_TESTS=OFF",
			"-DGGML_BUILD_EXAMPLES=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(blas_files)
		files.remove(vulkan_files)
	elseif sub == "blas" then
		files.keep(blas_files)
	elseif sub == "vulkan" then
		files.keep(vulkan_files)
	else
		files.keep(dev_files)
	end
	zlicense(src .. "/LICENSE")
end

-- Loads the backends in the directory given and lists their devices.
local probe = [==[
#include <ggml-backend.h>
#include <stdio.h>
#include <string.h>
int main(int argc, char **argv) {
	ggml_backend_load_all_from_path(argv[1]);
	if (!ggml_backend_dev_by_type(GGML_BACKEND_DEVICE_TYPE_CPU)) return 1;
	int blas = 0;
	for (size_t i = 0; i < ggml_backend_reg_count(); i++) {
		const char *name = ggml_backend_reg_name(ggml_backend_reg_get(i));
		printf("%s\n", name);
		if (strcmp(name, "BLAS") == 0) blas = 1;
	}
	return (argc > 2 && !blas) ? 2 : 0;
}]==]

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The CPU backends load from the staged directory and give a CPU
		-- device, and the BLAS backend (from the build) registers.
		main = [[
			ls "$ROOT"/usr/lib/libggml.so.* "$ROOT"/usr/lib/libggml-base.so.* >/dev/null
			ls "$ROOT"/usr/lib/ggml/libggml-cpu-*.so >/dev/null
			test ! -e "$ROOT/usr/lib/ggml/libggml-vulkan.so"
			printf '%s\n' "$PROBE" > probe.c
			cc probe.c -I"$SRC/include" -Lbuild/src -lggml -lggml-base -o probe
			mkdir -p backends
			cp "$ROOT"/usr/lib/ggml/libggml-cpu-*.so build/bin/libggml-blas.so backends/
			LD_LIBRARY_PATH="$PWD/build/src" ./probe "$PWD/backends" blas
		]],
		blas = [[
			test -f "$ROOT/usr/lib/ggml/libggml-blas.so"
			readelf -d "$ROOT/usr/lib/ggml/libggml-blas.so" | grep -q 'libopenblas\.so'
		]],
		-- A backend module ggml can load (no GPU is needed to list it).
		vulkan = [[
			test -f "$ROOT/usr/lib/ggml/libggml-vulkan.so"
			readelf -d "$ROOT/usr/lib/ggml/libggml-vulkan.so" | grep -q 'libvulkan\.so\.1'
			readelf -d "$ROOT/usr/lib/ggml/libggml-vulkan.so" | grep -q 'libshaderc_shared\.so\.1'
			readelf -Ws --dyn-syms "$ROOT/usr/lib/ggml/libggml-vulkan.so" | grep -q ' ggml_backend_init$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/ggml.h"
			test -f "$ROOT/usr/include/ggml-backend.h"
			test -f "$ROOT/usr/lib/cmake/ggml/ggml-config.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion ggml)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version, PROBE = probe })
	return true
end
