local version = ZOI.VERSION or "23.1.8"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- LLVM's release tarball, the one @core/llvm builds (same version, same
-- hash, from Gentoo's Manifest), also checked against its signature.
local sha512 =
	"373ab6cede3e9a41aed94eb49fb67ab9baf7d800ef911a78a71e81bad8baffa17f1606f3f7acacf9f2bf3d0a977d04b999530e8124527757e22356953be9ecbe"
-- LLVM's release managers (listed by Arch Linux; see @core/llvm, whose
-- committed keys these are).
local signing_keys = {
	"D574BD5D1D0E98895E3BF90044F2485E45D59042", -- Tobias Hieta
	"FFB3368980F3E6BB5737145A316C56D064CACBA5", -- Douglas Yung
	"71046D1E9C6656BDD61171873E83BABF4A4F9E85", -- Cullen Rhodes
}

-- As Arch Linux: libclc, the OpenCL C library, built with clang for SPIR-V
-- (32- and 64-bit, through @main/spirv-llvm-translator), AMD GCN and NVPTX,
-- one CMake build per target; the spirv-mesa3d links Mesa's rusticl looks
-- for, and the pkg-config file Arch Linux writes (upstream no longer
-- installs one when built per target). Its version follows @core/llvm's,
-- whose clang builds it. Architecture independent: the files are LLVM
-- bitcode and SPIR-V.

local targets = {
	"spirv32-unknown-unknown",
	"spirv64-unknown-unknown",
	"amdgcn-amd-amdhsa",
	"nvptx64-nvidia-cuda",
}

metadata({
	name = "libclc",
	repo = "main",
	version = version,
	revision = "1",
	description = "Library requirements of the OpenCL C programming language",
	website = "https://libclc.llvm.org/",
	git = "https://github.com/llvm/llvm-project",
	license = "Apache-2.0 WITH LLVM-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The LLVM Project",
		website = "https://llvm.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "libclc", pacman = "libclc", apt = "libclc-dev" },
	},
	tags = { "opencl", "library", "llvm", "spirv", "gpu" },
	sources = {
		{
			url = "https://github.com/llvm/llvm-project/releases/download/llvmorg-"
				.. version
				.. "/llvm-project-"
				.. version
				.. ".src.tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/spirv-llvm-translator",
				},
			},
		},
	},
})

local src = "llvm-project-" .. version .. ".src/libclc"

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			for target in $TARGETS; do
				cmake -S . -B "build-$target" -G Ninja \
					-DCMAKE_BUILD_TYPE=Release \
					-DCMAKE_INSTALL_PREFIX=/usr \
					-DCMAKE_C_COMPILER=clang \
					-DCMAKE_CXX_COMPILER=clang++ \
					-DLLVM_DEFAULT_TARGET_TRIPLE="$target"
				cmake --build "build-$target" -j"$(nproc)"
			done
		]],
			{ SRC = src, TARGETS = table.concat(targets, " ") }
		)
	end)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		for target in $TARGETS; do
			DESTDIR="$ROOT" cmake --install "build-$target"
		done
		ln -s spirv32-unknown-unknown/libclc.spv "$ROOT/usr/share/clc/spirv-mesa3d-.spv"
		ln -s spirv64-unknown-unknown/libclc.spv "$ROOT/usr/share/clc/spirv64-mesa3d-.spv"
		install -Dm644 /dev/stdin "$ROOT/usr/share/pkgconfig/libclc.pc" <<EOF
prefix=/usr
datarootdir=/usr/share
datadir=/usr/share
pkgdatadir=\${datadir}/clc
libexecdir=\${pkgdatadir}
Name: libclc
Description: Library requirements of the OpenCL C programming language
Version: $VER
EOF
	]],
		{ SRC = src, TARGETS = table.concat(targets, " "), VER = version }
	)
	zlicense(src .. "/LICENSE.TXT")
end

function test()
	-- Each target's library is staged; the SPIR-V ones are SPIR-V modules
	-- (magic number) behind the links Mesa uses, the others LLVM bitcode
	-- that llvm-bcanalyzer reads; pkg-config points at them.
	sh.run(
		[[
		c="$ROOT/usr/share/clc"
		for f in "$c/spirv-mesa3d-.spv" "$c/spirv64-mesa3d-.spv"; do
			test "$(od -An -tx4 -N4 "$f" | tr -d ' ')" = 07230203
		done
		for target in amdgcn-amd-amdhsa nvptx64-nvidia-cuda; do
			bc="$(ls "$c/$target"/*.bc | head -1)"
			llvm-bcanalyzer "$bc" >/dev/null
		done
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --variable=libexecdir libclc)" = /usr/share/clc
	]]
	)
	return true
end
