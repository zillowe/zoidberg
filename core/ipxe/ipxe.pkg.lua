local version = ZOI.VERSION or "2.0.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; matches
-- Arch's sha512sums. Upstream publishes no signature.
local sha512 =
	"e1fc1cb2deb0bf5da62bb6d1387f6ebf6a2b085afb3e4f787f133a25c7c81f523c205279357395a45014f7f557b4960eb280e9917f4fe1f852e73ad52c05387c"
-- EDK II, for its EfiRom tool only (the qemu ROMs' EFI images); the same
-- archive as @core/edk2-ovmf's (Alpine Linux's hash, sha512).
local edk2_version = "202611"
local edk2_sha512 =
	"c6b2f0201a316429176431b2c371cb4d2fab5a9e16412d593c6996c56c8dc79981289950d36663be7729b0e9a41d7c6419ebcaa676c01f462c23836bf28e2769"

-- iPXE, the network boot firmware, as Arch Linux builds it, with Arch's
-- options (files/general.h: HTTPS, NFS, IPv6, image trust and certificate
-- commands; no WEP or WPA): the plain images in /usr/share/ipxe, and a
-- parlex variant (files/parlex.ipxe embedded) that boots the newest Parlex
-- Linux release over HTTPS, as Arch's boots Arch's netboot service.
-- mkparlex serve chain-loads them over PXE (undionly.kpxe on BIOS,
-- snponly.efi on UEFI). Images:
--   ipxe.lkrn (a Linux kernel image, for GRUB or a boot loader),
--   ipxe.pxe and undionly.kpxe (BIOS PXE), and for x86_64 and 32-bit UEFI
--   (x86_64/, i386/) ipxe.efi and snponly.efi; each also as
--   ipxe-parlex.* (parlex-snponly.efi on UEFI).
--
-- The qemu sub-package is Fedora's ipxe-roms-qemu: the option ROMs of the
-- network cards QEMU emulates, built as Fedora's ipxe.spec builds them:
-- iPXE's qemu configuration (files/qemu-general.h on top of general.h:
-- Fedora's IPv6, HTTPS and NFS; no HTTPS in the EFI images, as Fedora), the
-- BIOS ROM and the x86_64 EFI driver of each card, the EFI driver made an
-- EFI option ROM (compressed) with EDK II's EfiRom, both joined with
-- util/catrom.pl and padded to 256 KiB. Installed as Fedora installs them:
-- the BIOS ROMs in /usr/share/ipxe/<pci id>.rom, the combined ones in
-- /usr/share/ipxe.efi/<pci id>.rom and QEMU's names for them
-- (pxe-<card>.rom, efi-<card>.rom) as links in /usr/share/ipxe/qemu, which
-- @core/qemu links into its data directory. Unlike Fedora, without its
-- patches: spec-compliant timeouts and the reverted virtio driver rewrite.
--
-- Every image here is x86 code (BIOS, x86_64 and i386 UEFI), built with the
-- host GCC: the recipe builds on x86_64 only. An arm64 build needs an x86
-- cross GCC, which Zoidberg does not have (Fedora builds the QEMU ROMs on
-- x86_64 only and ships them to every architecture); the images are the
-- same on every host.

metadata({
	name = "ipxe",
	repo = "core",
	version = version,
	revision = "2",
	description = "Network boot firmware (PXE, HTTP, HTTPS, iSCSI, NFS), with a Parlex netboot image",
	website = "https://ipxe.org/",
	git = "https://github.com/ipxe/ipxe",
	-- As Arch Linux: GPL-2.0 or later, with the UBDL exception.
	license = "GPL-2.0-or-later WITH UBDL-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael Brown and the iPXE contributors",
		website = "https://ipxe.org/",
	},
	-- Firmware for other machines (and for real-mode or EFI execution), not
	-- programs for this one: nothing to strip.
	debug = { strip = "none" },
	-- main: the boot images above
	-- qemu: the network card ROMs of QEMU (Fedora's ipxe-roms-qemu)
	sub_packages = { "main", "qemu" },
	main_subs = { "main" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "firmware", "networking", "netboot", "pxe" },
	sources = {
		{
			url = "https://github.com/ipxe/ipxe/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "ipxe-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/tianocore/edk2/archive/refs/tags/edk2-stable" .. edk2_version .. ".tar.gz",
			name = "edk2-" .. edk2_version .. ".tar.gz",
			sha512 = edk2_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/binutils",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/xz",
				},
			},
		},
	},
})

local src = "ipxe-" .. version
-- What each build makes (BIOS, x86_64 UEFI, 32-bit UEFI).
local targets = {
	"bin/ipxe.lkrn",
	"bin/ipxe.pxe",
	"bin/undionly.kpxe",
	"bin-x86_64-efi/ipxe.efi",
	"bin-x86_64-efi/snponly.efi",
	"bin-i386-efi/ipxe.efi",
	"bin-i386-efi/snponly.efi",
}
-- The network cards whose ROMs QEMU loads: PCI vendor and device ID, and
-- QEMU's name for the card (Fedora's list).
local qemu_roms = {
	{ "8086100e", "e1000" },
	{ "10ec8139", "rtl8139" },
	{ "1af41000", "virtio" },
	{ "808610d3", "e1000e" },
	{ "10222000", "pcnet" },
	{ "10ec8029", "ne2k_pci" },
	{ "80861209", "eepro100" },
	{ "15ad07b0", "vmxnet3" },
}

--- `qemu_roms` as words "<pci id>:<name>", for the shell.
local function qemu_rom_words()
	local words = {}
	for _, rom in ipairs(qemu_roms) do
		table.insert(words, rom[1] .. ":" .. rom[2])
	end
	return table.concat(words, " ")
end

function prepare()
	once.run("prepared", function()
		-- Arch Linux's options, as iPXE's local configuration, and the
		-- QEMU ROMs' changes to them (for CONFIG=qemu only).
		sh.run(
			[[
			install -m644 "$PKGLUADIR/files/general.h" "$SRC/src/config/local/general.h"
			install -Dm644 "$PKGLUADIR/files/qemu-general.h" "$SRC/src/config/local/qemu/general.h"
			# As edk2's recipes: warnings do not stop EfiRom's build.
			sed -e 's/ -Werror//g' -i "$EDK2"/BaseTools/Source/C/Makefiles/*.makefile
		]],
			{ SRC = src, EDK2 = "edk2-edk2-stable" .. edk2_version }
		)
	end)
end

function build()
	if SYSTEM.ARCH ~= "amd64" then
		error("ipxe: the images are x86 code, built with an x86 GCC (see the recipe)")
	end
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC/src"
			# The Parlex variant first (the embedded script), then the
			# plain images.
			make -j"$(nproc)" NO_WERROR=1 EMBED="$PKGLUADIR/files/parlex.ipxe" $TARGETS
			for t in $TARGETS; do
				d="$(dirname "$t")"; b="$(basename "$t")"
				case "$b" in
				ipxe.*) mv "$t" "$d/ipxe-parlex.${b#ipxe.}" ;;
				*) mv "$t" "$d/parlex-$b" ;;
				esac
			done
			make -j"$(nproc)" NO_WERROR=1 $TARGETS
		]],
			{ SRC = src, TARGETS = table.concat(targets, " ") }
		)
		-- The QEMU ROMs, as Fedora's ipxe.spec builds them, with EDK II's
		-- EfiRom (only it and the library it needs are built).
		sh.run(
			[[
			make -C "$EDK2/BaseTools/Source/C/Common"
			make -C "$EDK2/BaseTools/Source/C/EfiRom"
			efirom="$PWD/$EDK2/BaseTools/Source/C/bin/EfiRom"
			test -x "$efirom"
			cd "$SRC/src"
			mkdir -p bin-combined
			# Not called ROMS: iPXE's makefiles use that name themselves.
			for romstr in $QEMU_ROMS; do
				rom="${romstr%%:*}"
				make -j"$(nproc)" NO_WERROR=1 CONFIG=qemu "bin/$rom.rom"
				make -j"$(nproc)" NO_WERROR=1 CONFIG=qemu "bin-x86_64-efi/$rom.efidrv"
				vid="0x${rom%????}"
				did="0x${rom#????}"
				"$efirom" -f "$vid" -i "$did" --pci23 -ec "bin-x86_64-efi/$rom.efidrv" 					-o "bin-combined/$rom.eficrom"
				perl util/catrom.pl "bin/$rom.rom" "bin-combined/$rom.eficrom" > "bin-combined/$rom.rom"
				"$efirom" -d "bin-combined/$rom.rom"
				# Padded to 256 KiB, which it must fit in.
				truncate -s '>256K' "bin-combined/$rom.rom"
				test "$(stat -c %s "bin-combined/$rom.rom")" -le $((256 * 1024))
			done
		]],
			{ SRC = src, EDK2 = "edk2-edk2-stable" .. edk2_version, QEMU_ROMS = qemu_rom_words() }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "qemu" then
		sh.run(
			[[
			cd "$SRC/src"
			install -dm755 "$ROOT/usr/share/ipxe/qemu" "$ROOT/usr/share/ipxe.efi"
			for romstr in $QEMU_ROMS; do
				rom="${romstr%%:*}"
				name="${romstr#*:}"
				install -m644 "bin/$rom.rom" "$ROOT/usr/share/ipxe/$rom.rom"
				install -m644 "bin-combined/$rom.rom" "$ROOT/usr/share/ipxe.efi/$rom.rom"
				# QEMU's names for them, as Fedora.
				ln -s "../../ipxe/$rom.rom" "$ROOT/usr/share/ipxe/qemu/pxe-$name.rom"
				ln -s "../../ipxe.efi/$rom.rom" "$ROOT/usr/share/ipxe/qemu/efi-$name.rom"
			done
		]],
			{ SRC = src, QEMU_ROMS = qemu_rom_words() }
		)
		zlicense(src .. "/COPYING")
		zlicense(src .. "/COPYING.GPLv2")
		zlicense(src .. "/COPYING.UBDL")
		return
	end
	sh.run(
		[[
		cd "$SRC/src"
		dest="$ROOT/usr/share/ipxe"
		install -Dm644 bin/ipxe.lkrn bin/ipxe.pxe bin/undionly.kpxe \
			bin/ipxe-parlex.lkrn bin/ipxe-parlex.pxe bin/parlex-undionly.kpxe -t "$dest"
		for arch in x86_64 i386; do
			install -Dm644 "bin-$arch-efi/ipxe.efi" "bin-$arch-efi/snponly.efi" \
				"bin-$arch-efi/ipxe-parlex.efi" "bin-$arch-efi/parlex-snponly.efi" -t "$dest/$arch"
		done
		install -Dm644 "$PKGLUADIR/files/parlex.ipxe" -t "$dest"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.GPLv2")
	zlicense(src .. "/COPYING.UBDL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "qemu" then
		-- Every card has its BIOS ROM and its combined ROM, each an option
		-- ROM (0x55 0xAA) within 256 KiB; the combined one carries two
		-- images (two PCI data structures, the second of them EFI, code
		-- type 3), and QEMU's names lead to them.
		sh.run(
			[[
			for romstr in $QEMU_ROMS; do
				rom="${romstr%%:*}"
				name="${romstr#*:}"
				for f in "$ROOT/usr/share/ipxe/qemu/pxe-$name.rom" "$ROOT/usr/share/ipxe/qemu/efi-$name.rom"; do
					test -s "$f"
					test "$(od -An -tx1 -N2 "$f" | tr -d ' ')" = 55aa
					test "$(stat -L -c %s "$f")" -le $((256 * 1024))
				done
				efi="$ROOT/usr/share/ipxe.efi/$rom.rom"
				# From image to image as firmware reads them: a BIOS image
				# (code type 0), then the last one, for UEFI (3).
				u() { od -An -tu"$2" -j "$1" -N"$2" "$efi" | tr -d ' '; }
				at=0
				types=
				while :; do
					test "$(od -An -tx1 -j "$at" -N2 "$efi" | tr -d ' ')" = 55aa
					pcir=$((at + $(u $((at + 24)) 2)))
					test "$(tail -c "+$((pcir + 1))" "$efi" | head -c 4)" = PCIR
					types="$types$(u $((pcir + 20)) 1) "
					if [ $(($(u $((pcir + 21)) 1) & 128)) != 0 ]; then break; fi
					at=$((at + $(u $((pcir + 16)) 2) * 512))
				done
				test "$types" = "0 3 "
			done
		]],
			{ QEMU_ROMS = qemu_rom_words() }
		)
		return true
	end
	-- The images are there and are what they should be: PE images for each
	-- UEFI architecture (x86-64, i386), and the Parlex ones carry its
	-- script.
	sh.run([[
		d="$ROOT/usr/share/ipxe"
		pe_machine() { od -An -tx2 -j "$(($(od -An -tu4 -j 60 -N4 "$1") + 4))" -N2 "$1" | tr -d ' '; }
		test "$(pe_machine "$d/x86_64/ipxe.efi")" = 8664
		test "$(pe_machine "$d/i386/snponly.efi")" = 014c
		for f in ipxe.lkrn ipxe.pxe undionly.kpxe ipxe-parlex.pxe parlex-undionly.kpxe; do
			test -s "$d/$f"
		done
		grep -aq 'parlex-amd64.ipxe' "$d/x86_64/ipxe-parlex.efi"
		if grep -aq 'parlex-amd64.ipxe' "$d/x86_64/ipxe.efi"; then
			echo "the plain ipxe.efi embeds the Parlex script" >&2
			exit 1
		fi
	]])
	return true
end
