local version = ZOI.VERSION or "202611"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archives of the edk2 release tag and of the submodules the
-- firmware builds with; the hashes match Alpine Linux's APKBUILD (sha512),
-- which pins the same archives (OpenSSL as its 3.5.7 release tarball).
-- Upstream publishes no signatures.
local sha512 =
	"c6b2f0201a316429176431b2c371cb4d2fab5a9e16412d593c6996c56c8dc79981289950d36663be7729b0e9a41d7c6419ebcaa676c01f462c23836bf28e2769"
local openssl_version = "3.5.7"
local openssl_sha512 =
	"de5351d2d532e1a3908a738f7d8aae448d32bc60bdb24808c556a24bc37a3f53daedf12b5d432eeb8c235e16939d842f908332ede8a447ca103ad1c493c820d7"
local mbedtls_version = "3.6.6"
local mbedtls_sha512 =
	"34d2ddd83275674661c1bd4a9a2c7f9d2ece9bbee6410c769d84d20924bbda18870761cf29a133488c9d851fa48719458d4b1e28c686b70f82d3945f106f50fd"
local libspdm_version = "3.8.2"
local libspdm_sha512 =
	"3e7af99d55bc042636b48a5c9b35fce26d80bd60680d5003c3239f4daa5d4cd8e5b79905868da22e002820981a35a8efc496cc3ab4208e72c60ec6f8bd78a928"
local libfdt_version = "1.7.2-2"
local libfdt_sha512 =
	"f38526031e83aad005ac7e30a618b6cb40649ca69c616a1d1b561855130638b4892e7b1644a72d3edce9086d5066bb73d4ecf9da4dc31dd529ca11a8253d4d61"
local libtl_commit = "cc54d78fec7de17fac2ec892ca958d386e14b0d2"
local libtl_sha512 =
	"a727cf09fe835a20f75c283eef310d3785ce2a3b80a848c9beddda71f188af2649b70016e908d489dd80e8052cd8e3bfdee153875513940ec5af294c924991e5"
local mipisyst_commit = "370b5944c046bab043dd8b133727b2135af7747a"
local mipisyst_sha512 =
	"de6888577ceab7ab6915d792f3c48248cfa53357ccd310fc7f7eae4d25a932de8c7c23e5b898c9ebf61cf86cb538277273f2eb131a628b3bf0d46c9a3b9b6686"
-- brotli, for BaseTools and the firmware's decompressor, as
-- @core/edk2-shell pins it (Gentoo's archive and hash).
local brotli_version = "1.2.1"
local brotli_sha512 =
	"460591287d428c8b5a8a2766b5b424d14501fcda12c7118b8f3cc4bfae44b90ac75ca156557f07b6e22542612724d904533e5f70019be07dbbb604c46f03ab69"

-- UEFI firmware for virtual machines from TianoCore's EDK II, built as Arch
-- Linux's edk2-ovmf and edk2-aarch64 packages (edk2's PKGBUILD): 4 MB
-- flash images with HTTP boot, IPv6, TLS and TPM 1.2/2.0 support, and the
-- QEMU firmware descriptors (files/, Arch's; their hashes match Arch's
-- PKGBUILD) through which QEMU and libvirt find them.
--   main:    OVMF for x86_64: without Secure Boot, with Secure Boot and SMM
--            (built for IA32 and X64, as Arch), and the microvm image
--   aarch64: ArmVirtQemu (AAVMF) for QEMU's aarch64 virt machine, with
--            Secure Boot
-- Arch's IA32 descriptors name images its package does not ship and are
-- left out; edk2-riscv64 and the UEFI shell (@core/edk2-shell) are not
-- built here.
--
-- Both firmware architectures are built on either host: the host's own with
-- GCC (as Arch Linux), the other one with Clang and LLD (edk2's CLANGDWARF
-- toolchain), where Arch Linux uses a GCC cross compiler, which Zoidberg
-- does not have.

metadata({
	name = "edk2-ovmf",
	repo = "core",
	version = version,
	revision = "1",
	description = "UEFI firmware for virtual machines (OVMF for x86_64, AAVMF for aarch64)",
	website = "https://github.com/tianocore/tianocore.github.io/wiki/OVMF",
	git = "https://github.com/tianocore/edk2",
	-- As Arch Linux: EDK II, OpenSSL and Mbed TLS (Apache-2.0), brotli (MIT).
	license = "BSD-2-Clause-Patent AND Apache-2.0 AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "TianoCore and the EDK II contributors",
		website = "https://www.tianocore.org/",
	},
	sub_packages = { "main", "aarch64" },
	main_subs = { "main" },
	-- Firmware for virtual machines, not programs for this system: nothing
	-- to strip.
	debug = { strip = "none" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- The firmware runs in guests: the same images serve every host.
	sub_compat = {
		main = { hints = { dnf = "edk2-ovmf", pacman = "edk2-ovmf", apt = "ovmf" } },
		aarch64 = { hints = { dnf = "edk2-aarch64", pacman = "edk2-aarch64", apt = "qemu-efi-aarch64" } },
	},
	tags = { "c", "firmware", "uefi", "qemu", "virtualization" },
	sources = {
		{
			url = "https://github.com/tianocore/edk2/archive/refs/tags/edk2-stable" .. version .. ".tar.gz",
			name = "edk2-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/openssl/openssl/releases/download/openssl-"
				.. openssl_version
				.. "/openssl-"
				.. openssl_version
				.. ".tar.gz",
			sha512 = openssl_sha512,
		},
		{
			url = "https://github.com/Mbed-TLS/mbedtls/archive/v" .. mbedtls_version .. ".tar.gz",
			name = "mbedtls-" .. mbedtls_version .. ".tar.gz",
			sha512 = mbedtls_sha512,
		},
		{
			url = "https://github.com/DMTF/libspdm/archive/refs/tags/" .. libspdm_version .. ".tar.gz",
			name = "libspdm-" .. libspdm_version .. ".tar.gz",
			sha512 = libspdm_sha512,
		},
		{
			url = "https://github.com/devicetree-org/pylibfdt/archive/refs/tags/v" .. libfdt_version .. ".tar.gz",
			name = "libfdt-" .. libfdt_version .. ".tar.gz",
			sha512 = libfdt_sha512,
		},
		{
			url = "https://github.com/TF-Shared/transfer-list-library/archive/" .. libtl_commit .. ".tar.gz",
			name = "libtl-" .. libtl_commit .. ".tar.gz",
			sha512 = libtl_sha512,
		},
		{
			url = "https://github.com/MIPI-Alliance/public-mipi-sys-t/archive/" .. mipisyst_commit .. ".tar.gz",
			name = "mipi-sys-t-" .. mipisyst_commit .. ".tar.gz",
			sha512 = mipisyst_sha512,
		},
		{
			url = "https://github.com/google/brotli/archive/v" .. brotli_version .. ".tar.gz",
			name = "brotli-" .. brotli_version .. ".tar.gz",
			sha512 = brotli_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acpica",
					"zoi:@core/binutils",
					"zoi:@core/gcc",
					-- The other architecture's firmware (CLANGDWARF).
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:lld",
					"zoi:@core/make",
					"zoi:@core/nasm",
					"zoi:@core/python",
					-- libuuid, for BaseTools
					"zoi:@core/util-linux",
				},
			},
		},
	},
})

local src = "edk2-edk2-stable" .. version

-- The EDK II architecture of this system, which GCC builds; the other one
-- is built with Clang.
local native = SYSTEM.ARCH == "arm64" and "AARCH64" or "X64"

--- The edk2 toolchain tag that builds firmware for `arch`.
local function toolchain(arch)
	return arch == native and "GCC" or "CLANGDWARF"
end

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$EDK2"
			top="$PWD/.."
			# Each submodule, from its own archive (as Alpine Linux).
			link() {
				rmdir "$2"
				ln -sfT "$top/$1" "$2"
			}
			link "brotli-$BROTLI" BaseTools/Source/C/BrotliCompress/brotli
			link "brotli-$BROTLI" MdeModulePkg/Library/BrotliCustomDecompressLib/brotli
			link "public-mipi-sys-t-$MIPISYST" MdePkg/Library/MipiSysTLib/mipisyst
			link "openssl-$OPENSSL" CryptoPkg/Library/OpensslLib/openssl
			link "mbedtls-$MBEDTLS" CryptoPkg/Library/MbedTlsLib/mbedtls
			link "libspdm-$LIBSPDM" SecurityPkg/DeviceSecurity/SpdmLib/libspdm
			link "pylibfdt-$LIBFDT" MdePkg/Library/BaseFdtLib/libfdt
			link "transfer-list-library-$LIBTL" MdePkg/Library/ArmTransferListLib/libtl
			test -f CryptoPkg/Library/OpensslLib/openssl/include/openssl/opensslv.h.in
			# As Arch Linux: warnings do not stop the build.
			sed -e 's/ -Werror//g' -i BaseTools/Conf/*.template BaseTools/Source/C/Makefiles/*.makefile
		]],
			{
				EDK2 = src,
				BROTLI = brotli_version,
				MIPISYST = mipisyst_commit,
				OPENSSL = openssl_version,
				MBEDTLS = mbedtls_version,
				LIBSPDM = libspdm_version,
				LIBFDT = libfdt_version,
				LIBTL = libtl_commit,
			}
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			# (Not $SRC: make takes the environment's variables, and edk2's
			# antlr makefile has its own SRC.)
			cd "$EDK2"
			# The host's compiler for GCC builds (no cross prefix); clang and
			# the LLVM tools from PATH for CLANGDWARF ones.
			export GCC_BIN="" GCC_AARCH64_PREFIX="" CLANG_BIN=""
			# BaseTools are programs for this system: the distribution's
			# flags. The firmware chooses its own.
			make -C BaseTools -j"$(nproc)"
			unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
			set +eu
			. ./edksetup.sh
			set -eu

			# Arch Linux's options for every image.
			efi="-D FD_SIZE_4MB -D NETWORK_HTTP_BOOT_ENABLE -D NETWORK_IP6_ENABLE
				-D NETWORK_TLS_ENABLE -D TPM_ENABLE -D TPM1_ENABLE -D TPM2_ENABLE"
			common="-b RELEASE -n $(nproc)"

			# OVMF with microvm support.
			build -p OvmfPkg/Microvm/MicrovmX64.dsc -a X64 -t "$TC_X64" $common $efi
			mv Build/MicrovmX64 Build/MicrovmX64-4mb
			# OVMF with Secure Boot and SMM (IA32 PEI, X64 DXE).
			build -p OvmfPkg/OvmfPkgIa32X64.dsc -a IA32 -a X64 -t "$TC_X64" $common $efi \
				-D SECURE_BOOT_ENABLE -D SMM_REQUIRE
			mv Build/Ovmf3264 Build/Ovmf3264-secure-4mb
			# OVMF without Secure Boot.
			build -p OvmfPkg/OvmfPkgX64.dsc -a X64 -t "$TC_X64" $common $efi
			mv Build/OvmfX64 Build/OvmfX64-4mb

			# ArmVirtQemu (AAVMF) with Secure Boot, padded to the 64 MB flash
			# of QEMU's virt machine.
			build -p ArmVirtPkg/ArmVirtQemu.dsc -a AARCH64 -t "$TC_AARCH64" $common $efi \
				-D SECURE_BOOT_ENABLE
			for f in QEMU_EFI.fd QEMU_VARS.fd; do
				dd if=/dev/null of="Build/ArmVirtQemu-AArch64/RELEASE_$TC_AARCH64/FV/$f" bs=1M seek=64
			done
		]],
			{ EDK2 = src, TC_X64 = toolchain("X64"), TC_AARCH64 = toolchain("AARCH64") }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		sh.run(
			[[
			cd "$EDK2"
			d="$ROOT/usr/share/edk2/x64"
			fv="RELEASE_$TC/FV"
			install -Dm644 "Build/OvmfX64-4mb/$fv/OVMF.fd" "$d/OVMF.4m.fd"
			install -Dm644 "Build/OvmfX64-4mb/$fv/OVMF_CODE.fd" "$d/OVMF_CODE.4m.fd"
			install -Dm644 "Build/OvmfX64-4mb/$fv/OVMF_VARS.fd" "$d/OVMF_VARS.4m.fd"
			install -Dm644 "Build/Ovmf3264-secure-4mb/$fv/OVMF_CODE.fd" "$d/OVMF_CODE.secboot.4m.fd"
			install -Dm644 "Build/MicrovmX64-4mb/$fv/MICROVM.fd" "$d/MICROVM.4m.fd"
			# QEMU's firmware descriptors.
			install -Dm644 "$PKGLUADIR"/files/*-edk2-ovmf-*.json -t "$ROOT/usr/share/qemu/firmware/"
			# As Arch Linux: the older OVMF locations, and the one some
			# programs (lxd) look in.
			ln -s edk2 "$ROOT/usr/share/ovmf"
			ln -s edk2 "$ROOT/usr/share/edk2-ovmf"
			ln -s edk2 "$ROOT/usr/share/OVMF"
			install -Dm644 OvmfPkg/README ReadMe.rst Maintainers.txt -t "$ROOT/usr/share/doc/edk2-ovmf/"
		]],
			{ EDK2 = src, TC = toolchain("X64") }
		)
		zlicense(src .. "/OvmfPkg/License.txt", "OvmfPkg.License.txt")
	elseif sub == "aarch64" then
		sh.run(
			[[
			cd "$EDK2"
			d="$ROOT/usr/share/edk2/aarch64"
			install -Dm644 "Build/ArmVirtQemu-AArch64/RELEASE_$TC"/FV/QEMU_EFI.fd \
				"Build/ArmVirtQemu-AArch64/RELEASE_$TC"/FV/QEMU_VARS.fd -t "$d/"
			install -Dm644 "$PKGLUADIR/files/60-edk2-aarch64.json" -t "$ROOT/usr/share/qemu/firmware/"
			# As Arch Linux: the UEFI short name, and the paths libvirt
			# expects.
			ln -s aarch64 "$ROOT/usr/share/edk2/aa64"
			install -dm755 "$ROOT/usr/share/AAVMF"
			ln -s ../edk2/aarch64/QEMU_EFI.fd "$ROOT/usr/share/AAVMF/AAVMF_CODE.fd"
			ln -s ../edk2/aarch64/QEMU_VARS.fd "$ROOT/usr/share/AAVMF/AAVMF_VARS.fd"
		]],
			{ EDK2 = src, TC = toolchain("AARCH64") }
		)
	end

	zlicense(src .. "/License.txt")
	zlicense("openssl-" .. openssl_version .. "/LICENSE.txt", "LICENSE.openssl")
	zlicense("mbedtls-" .. mbedtls_version .. "/LICENSE", "LICENSE.mbedtls")
	zlicense("brotli-" .. brotli_version .. "/LICENSE", "LICENSE.brotli")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- The 4 MB images (the combined one 4 MiB, code and variables
		-- adding up to it), each ending in a firmware volume, and the
		-- descriptors naming files that exist.
		sh.run([[
			d="$ROOT/usr/share/edk2/x64"
			test "$(stat -c %s "$d/OVMF.4m.fd")" -eq 4194304
			test "$(( $(stat -c %s "$d/OVMF_CODE.4m.fd") + $(stat -c %s "$d/OVMF_VARS.4m.fd") ))" -eq 4194304
			test "$(stat -c %s "$d/OVMF_CODE.secboot.4m.fd")" -eq "$(stat -c %s "$d/OVMF_CODE.4m.fd")"
			test -s "$d/MICROVM.4m.fd"
			# The firmware volume signature (_FVH) of the code image.
			grep -q _FVH "$d/OVMF_CODE.4m.fd"
			for j in "$ROOT"/usr/share/qemu/firmware/*.json; do
				for f in $(sed -n 's/.*"filename": "\(.*\)".*/\1/p' "$j"); do
					test -s "$ROOT$f"
				done
			done
		]])
	elseif sub == "aarch64" then
		sh.run([[
			d="$ROOT/usr/share/edk2/aarch64"
			test "$(stat -c %s "$d/QEMU_EFI.fd")" -eq 67108864
			test "$(stat -c %s "$d/QEMU_VARS.fd")" -eq 67108864
			grep -q _FVH "$d/QEMU_EFI.fd"
			test -s "$ROOT/usr/share/AAVMF/AAVMF_CODE.fd"
		]])
	end
	return true
end
