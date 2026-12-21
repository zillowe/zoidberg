local version = ZOI.VERSION or "1.4"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.4 tag; the hash matches Fedora's sources file
-- (SHA512; Arch Linux's PKGBUILD lists the same archive's sha256).
-- Upstream signs nothing.
local sha512 =
	"6b292a2448e2df8870f4df22bdc5f9432ebce79fbb6cb8dd7ad43493730f47318aac411ecfa28449a16b95fb577427c410a74d8a44fef7d65bbdaedbd013055f"

-- DLPack, the common in-memory tensor structure that frameworks exchange
-- tensors through, as Arch Linux builds it: the header-only C API
-- (dlpack/dlpack.h) and its CMake package. ONNX Runtime
-- (@main/onnxruntime) builds its DLPack support against it instead of
-- downloading it. Upstream's mock test program only checks that the header
-- compiles (Arch Linux does not run it); test() builds a program through
-- the staged CMake package.

metadata({
	name = "dlpack",
	repo = "main",
	version = version,
	revision = "1",
	description = "Open in-memory tensor structure for sharing tensors among frameworks",
	website = "https://dmlc.github.io/dlpack/latest/",
	git = "https://github.com/dmlc/dlpack",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The DLPack contributors",
		website = "https://github.com/dmlc/dlpack",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "dlpack-devel", pacman = "dlpack", apt = "libdlpack-dev" },
	},
	tags = { "c", "library", "header-only", "machine-learning" },
	sources = {
		{
			url = "https://github.com/dmlc/dlpack/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "dlpack-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
})

local src = "dlpack-" .. version

function build()
	-- The mock program is upstream's header compile check; test() covers it.
	cmake.configure(src, "build", {
		"-DBUILD_MOCK=OFF",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	-- A C program fills a DLTensor through the staged CMake package.
	sh.run([=[
		test -f "$ROOT/usr/include/dlpack/dlpack.h"
		t="$(mktemp -d)"
		cat > "$t/t.c" <<'C'
#include <dlpack/dlpack.h>
#include <stdint.h>
int main(void)
{
	float data[6] = { 0 };
	int64_t shape[2] = { 2, 3 };
	DLTensor t = { 0 };
	t.data = data;
	t.device.device_type = kDLCPU;
	t.ndim = 2;
	t.dtype.code = kDLFloat;
	t.dtype.bits = 32;
	t.dtype.lanes = 1;
	t.shape = shape;
	return (DLPACK_MAJOR_VERSION >= 1 && t.shape[1] == 3) ? 0 : 1;
}
C
		cat > "$t/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(zoiprobe LANGUAGES C)
find_package(dlpack CONFIG REQUIRED)
add_executable(t t.c)
target_link_libraries(t PRIVATE dlpack::dlpack)
EOF
		cmake -S "$t" -B "$t/b" -G Ninja -DCMAKE_PREFIX_PATH="$ROOT/usr"
		cmake --build "$t/b"
		"$t/b/t"
		rm -r "$t"
	]=])
	return true
end
