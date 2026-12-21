local version = ZOI.VERSION or "12.12.0"
local sh = REQUIRE("sh")
-- The release tarball, also checked against its signature when building
-- (Arch Linux builds the signed git tag).
local sha512 =
	"bc144c8e7f8241e82bd8edca20a62a0a7e3559588d6903c251ed5c49c40aa49e6403708fa5cc8833283207f4dac130165b55ea2619d4b6ad82d1c7445f55e85b"
-- Release signing key (Mintsuki), one of those Arch Linux lists.
local signing_key = "05D29860D0A0668AAEFB9D691F3C021BECA23821"

metadata({
	name = "limine",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = "https://github.com/Limine-Bootloader/Limine/releases/download/v" .. version .. "/limine-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/llvm",
					"zoi:@core/llvm:clang",
					"zoi:@core/llvm:lld",
					"zoi:@core/make",
					-- sfdisk, for test()'s disk image
					"zoi:@core/util-linux",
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
local opts = { check = true, env = { VER = version } }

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
	-- firmware downloaded at test time), which the build machine lacks.
	-- Here: the host tool and boot files, the EFI loaders being PE images,
	-- and `limine bios-install` putting its boot code into a partitioned
	-- disk image's MBR (keeping the partition table).
	sh.run(
		[[
		L="$ROOT/usr/share/limine"
		"$ROOT/usr/bin/limine" --version | grep -qF "$VER"
		for f in limine-bios.sys limine-bios-cd.bin limine-bios-pxe.bin \
			limine-uefi-cd.bin BOOTIA32.EFI BOOTX64.EFI; do
			test -s "$L/$f"
		done
		test "$(head -c 2 "$L/BOOTX64.EFI")" = MZ
		test "$(head -c 2 "$L/BOOTIA32.EFI")" = MZ
		w="$(mktemp -d "$PWD/limine-test.XXXXXX")"
		truncate -s 32M "$w/disk.img"
		printf 'label: dos\n,,L,*\n' | sfdisk -q "$w/disk.img"
		"$ROOT/usr/bin/limine" bios-install "$w/disk.img"
		test "$(od -An -tx1 -j510 -N2 "$w/disk.img" | tr -d ' ')" = 55aa
		test "$(od -An -tx1 -j446 -N1 "$w/disk.img" | tr -d ' ')" = 80
		test -n "$(head -c 440 "$w/disk.img" | tr -d '\000')"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
