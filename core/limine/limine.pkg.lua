local version = ZOI.VERSION or "12.11.3"
-- The release tarball. The hash matches Alpine Linux's APKBUILD (Arch Linux
-- builds the signed git tag).
local sha512 = "fe9e43435d32af39e4922708e524cfa2d75f2493361cc9c823e0e0efe0f8da69d7e661e3860b7112a04f70b622c8fadc0589a96c302b1307c108709ac5d0abc7"
-- Release signing key (Mintsuki), one of those Arch Linux lists.
local signing_key = "05D29860D0A0668AAEFB9D691F3C021BECA23821"

metadata({
	name = "limine",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Modern, secure, portable, multiprotocol bootloader and boot manager",
	website = "https://limine-bootloader.org",
	git = "https://github.com/Limine-Bootloader/Limine",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mintsuki and the Limine contributors",
		website = "https://limine-bootloader.org",
	},
	bins = { "limine" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "limine" },
		hints = { dnf = "limine", pacman = "limine" },
	},
	tags = { "c", "bootloader", "boot", "efi" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:lld",
					"zoi:@core/make",
					"zoi:@core/nasm",
					-- mformat and mcopy, for the FAT image in limine-uefi-cd.bin.
					"zoi:@core/mtools",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		optional = {
			"zoi:@core/efibootmgr:to add a UEFI boot entry for Limine",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "limine-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://github.com/Limine-Bootloader/Limine/releases/download/v$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/limine-$VER.tar.gz" -o "limine-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/limine-$VER.tar.gz.sig" -o "limine-$VER.tar.gz.sig"
		echo "$SHA512  limine-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "limine-$VER.tar.gz"]], opts)
end

function build()
	-- The release tarball ships configure, so Arch Linux's ./bootstrap is not
	-- needed. Parlex is x86_64 only, so instead of Arch's --enable-all this
	-- builds the x86 ports: BIOS (disk, CD and PXE), IA-32 and x86-64 UEFI,
	-- and the UEFI CD image a hybrid ISO boots from. The boot loader itself
	-- is built with clang and lld (configure's default); the host tool
	-- (`limine`) with the system compiler.
	cmd(
		[[
		cd "limine-$VER"
		./configure \
			--prefix=/usr \
			--enable-bios \
			--enable-bios-cd \
			--enable-bios-pxe \
			--enable-uefi-ia32 \
			--enable-uefi-x86-64 \
			--enable-uefi-cd
		make
	]],
		opts
	)
end

function package()
	-- As Arch Linux: the host tool in /usr/bin and the boot loader files in
	-- /usr/share/limine (limine-bios.sys, limine-bios-cd.bin,
	-- limine-bios-pxe.bin, limine-uefi-cd.bin, BOOTIA32.EFI, BOOTX64.EFI),
	-- from where an installer copies them onto the boot partition and runs
	-- `limine bios-install <disk>` for BIOS booting.
	cmd([[make -C "limine-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("limine-" .. version .. "/COPYING")
end

function test()
	-- Upstream's `make check` boots test kernels in QEMU (with OVMF
	-- firmware downloaded at test time), which the build host lacks; this
	-- checks the host tool and the installed boot files.
	cmd(
		[[
		"$ROOT/usr/bin/limine" --version | grep -F "$VER"
		for f in limine-bios.sys limine-bios-cd.bin limine-bios-pxe.bin \
			limine-uefi-cd.bin BOOTIA32.EFI BOOTX64.EFI; do
			test -s "$ROOT/usr/share/limine/$f"
		done
	]],
		opts
	)
	return true
end
