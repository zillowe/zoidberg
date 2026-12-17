local version = ZOI.VERSION or "2.0.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; matches
-- Arch's sha512sums. Upstream publishes no signature.
local sha512 =
	"e1fc1cb2deb0bf5da62bb6d1387f6ebf6a2b085afb3e4f787f133a25c7c81f523c205279357395a45014f7f557b4960eb280e9917f4fe1f852e73ad52c05387c"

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

metadata({
	name = "ipxe",
	repo = "core",
	version = version,
	revision = "1",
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

function prepare()
	once.run("prepared", function()
		-- Arch Linux's options, as iPXE's local configuration.
		sh.run([[install -m644 "$PKGLUADIR/files/general.h" "$SRC/src/config/local/general.h"]], { SRC = src })
	end)
end

function build()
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
	end)
end

function package()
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

function test()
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
		! grep -aq 'parlex-amd64.ipxe' "$d/x86_64/ipxe.efi"
	]])
	return true
end
