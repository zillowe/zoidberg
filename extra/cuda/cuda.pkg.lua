-- Version: a CUDA Toolkit release. Before updating, check that
-- @extra/nvidia-utils is a driver this toolkit supports (CUDA's release
-- notes list the minimum driver for each release), as Arch Linux does.
local version = ZOI.VERSION or "13.5.1"
local sh = REQUIRE("sh")
-- Repackaged upstream binary (Zoidberg guidelines, 3.4): NVIDIA's CUDA
-- Toolkit (nvcc, the CUDA runtime and math libraries, CUPTI, the sanitizer
-- and the debugger) is proprietary and published only as binaries.
--
-- NVIDIA's local installer (cuda_<version>_linux.run; _linux_sbsa.run on
-- arm64), pinned by the sha512 in Arch Linux's cuda PKGBUILD for this
-- version (one per architecture; only amd64 is enabled for now). NVIDIA
-- signs nothing.
local run_sha512 = {
	x86_64 = "8065e1affc1c0dc74e18a4e9990dda92585944791e02a9e62083dcd85f7d8677905b11bebc9bff691912746c33cec5aec48a41fc8f27c1c342856a4945429697",
	aarch64 = "27b1b84df4d978f32feff055a925c03c94154b3c2104012b30e3802a275fb54b6dec27c09a90b57ac822b60ed6cb284257d1e247d5419a3a5c30a2ebe4bbc3ae",
}
local carch = ({ amd64 = "x86_64", arm64 = "aarch64" })[SYSTEM.ARCH] or "x86_64"
local run = "cuda_" .. version .. "_linux" .. (carch == "aarch64" and "_sbsa" or "") .. ".run"
--
-- Redistributable: the CUDA EULA's "Operating Systems" clause lets the
-- parts of the toolkit made for Linux "be copied and redistributed ...
-- provided that the object code files are not modified in any way"; Arch
-- Linux and Debian (non-free) ship it whole. Nothing is stripped
-- (debug.strip is off) and Zoi relocates only files in the package store,
-- never /opt, so the binaries are staged byte for byte; the only changes
-- are Arch Linux's, to text files (host_config.h and the samples'
-- Makefiles).
--
-- As Arch Linux builds cuda: the toolkit in /opt/cuda without the
-- uninstaller, the Nsight Eclipse plugin and Nsight Compute/Systems (Arch
-- Linux packages them separately; Zoidberg does not yet), CUPTI's headers
-- and libraries moved next to the others, compute-sanitizer on the PATH,
-- the host compiler version check removed (nvcc takes Parlex's GCC, which
-- NVIDIA may not list yet; NVCC_CCBIN points it at /usr/bin/g++), and Arch
-- Linux's profile script, fish configuration, ld.so.conf entry and
-- pkg-config files (files/, checked against the sha512 values in its
-- PKGBUILD). Unlike Arch Linux, CCCL (Thrust, CUB, libcu++) stays the copy
-- the toolkit bundles: Zoidberg has no separate cccl package.
--
-- Huge: the installer is several gigabytes and the staged toolkit larger.

metadata({
	name = "cuda",
	repo = "extra",
	version = version,
	revision = "2",
	-- NVIDIA's binaries, byte for byte (Arch Linux: !strip !debug).
	debug = { strip = false },
	description = "NVIDIA's GPU programming toolkit",
	website = "https://developer.nvidia.com/cuda-zone",
	license = "LicenseRef-NVIDIA-CUDA",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NVIDIA Corporation",
		website = "https://developer.nvidia.com/cuda-toolkit",
	},
	bins = { "nvcc", "cuda-gdb", "compute-sanitizer" },
	provides = { "cuda-toolkit", "libcudart.so", "libcublas.so", "libcusolver.so", "libcusparse.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" },
		timeout = "5h",
	},
	types = { "pre-compiled" },
	zoios = true,
	tags = { "cuda", "gpu", "nvidia", "compiler", "sdk", "proprietary" },
	sources = {
		{
			url = "https://developer.download.nvidia.com/compute/cuda/" .. version .. "/local_installers/" .. run,
			sha512 = run_sha512[carch],
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/findutils",
					"zoi:@core/gzip",
					"zoi:@core/sed",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/python",
			-- As Arch Linux (opencl-nvidia).
			"zoi:@extra/nvidia-utils:opencl",
		},
		optional = {
			"zoi:@core/gcc: the host compiler nvcc runs (NVCC_CCBIN)",
			"zoi:@core/gdb: for cuda-gdb",
			"zoi:@extra/nvidia-utils: the NVIDIA driver (not needed in CDI containers)",
		},
	},
	test = {
		required = {
			-- nvcc's host compiler and the pkg-config check
			"zoi:@core/gcc",
			"zoi:@core/pkgconf",
		},
	},
})

local env = { RUN = run }

function build()
	-- Unpacked here, not in prepare(): the source bundle (.zsa) carries what
	-- prepare() leaves, and the installer with its unpacked files is 8 GB,
	-- over GitLab's 5 GB limit for a package file.
	sh.run([[sh "$RUN" --target "$PWD" --noexec]], env)
	-- Arch Linux's build(), but for the CCCL symlinks (see the top).
	sh.run([[
		prep="$PWD/prep"
		cd builds
		find . -name cuda-uninstaller -delete
		rm -r bin
		rm -r integration
		rm version.json
		rm -rf cuda_nsight
		rm -r nsight_compute nsight_systems

		mkdir -p "$prep/opt/cuda"
		mv cuda_sanitizer_api/compute-sanitizer "$prep/opt/cuda/"
		rmdir cuda_sanitizer_api
		mkdir -p "$prep/opt/cuda/bin"
		ln -s ../compute-sanitizer/compute-sanitizer "$prep/opt/cuda/bin/compute-sanitizer"

		mv EULA.txt "$prep/opt/cuda/"
		for lib in *; do
			cp -alr --force "$lib"/* "$prep/opt/cuda/"
			rm -r "$lib"
		done

		mv "$prep"/opt/cuda/extras/CUPTI/include/* "$prep/opt/cuda/include/"
		mv "$prep"/opt/cuda/extras/CUPTI/lib64/* "$prep/opt/cuda/lib64/"
		rmdir "$prep"/opt/cuda/extras/CUPTI/include "$prep"/opt/cuda/extras/CUPTI/lib64

		rm "$prep/opt/cuda/include/include"
		rm "$prep/opt/cuda/lib64/lib64"
		ln -s lib64 "$prep/opt/cuda/lib"

		sed -i "/.*unsupported GNU version.*/d" "$prep/opt/cuda/include/crt/host_config.h"
		sed -i "/.*unsupported clang version.*/d" "$prep/opt/cuda/include/crt/host_config.h"

		find "$prep/opt/cuda" -name Makefile -exec sed -i "s|/usr/local/cuda|/opt/cuda|g" {} +
	]])
end

function package()
	sh.run([[
		cp -a prep/. "$ROOT/"
		install -Dm644 -t "$ROOT/usr/lib/pkgconfig" "$PKGLUADIR"/files/*.pc
		install -Dm644 "$PKGLUADIR/files/cuda.sh" -t "$ROOT/etc/profile.d"
		install -Dm644 "$PKGLUADIR/files/cuda.fish" -t "$ROOT/usr/share/fish/vendor_conf.d"
		install -Dm644 "$PKGLUADIR/files/cuda.conf" -t "$ROOT/etc/ld.so.conf.d"
	]])
	zlicense("prep/opt/cuda/EULA.txt", "EULA.txt")
end

function test()
	-- nvcc runs and reports this release; the runtime, cuBLAS and NVRTC
	-- are there with their pkg-config files; a CUDA C++ program compiles
	-- to host code and PTX (no GPU needed); Arch Linux's host_config.h
	-- change is in place and the binaries are NVIDIA's.
	sh.run(
		[[
		C="$ROOT/opt/cuda"
		"$C/bin/nvcc" --version | grep -q "release ${VER%.*}"
		test -e "$C/lib64/libcudart.so"
		test -e "$C/lib64/libcublas.so"
		test -e "$C/lib64/libnvrtc.so"
		test -L "$C/lib"
		test -x "$C/bin/compute-sanitizer"
		! grep -q 'unsupported GNU version' "$C/include/crt/host_config.h"
		PKG_CONFIG_SYSROOT_DIR="$ROOT" pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists cudart cublas nvrtc
		w="$(mktemp -d "$PWD/cuda-test.XXXXXX")"
		printf '%s\n' '__global__ void k(float *x) { x[threadIdx.x] *= 2.0f; }' \
			'int main() { return 0; }' > "$w/t.cu"
		"$C/bin/nvcc" -ccbin g++ -ptx -o "$w/t.ptx" "$w/t.cu"
		grep -q '.entry' "$w/t.ptx"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
