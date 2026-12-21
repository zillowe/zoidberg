local version = ZOI.VERSION or "6.04.pre3.r3.g05ac953c"
local commit = "05ac953c23f90b2328d393f7eecde96e41aed067"
-- Upstream has not released since 6.04-pre3 (2019). As Arch Linux, this
-- builds the later git commit above (update it with the version), cloned
-- and checked by its commit ID: the build reverts an upstream commit and
-- checks out the gnu-efi submodule, so it needs the git history, and no
-- published checksum covers a snapshot of this commit. The gnu-efi
-- submodule is pinned by the commit the syslinux tree records.

metadata({
	name = "syslinux",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Collection of boot loaders that boot from FAT, ext2/3/4 and btrfs filesystems, from CDs and via PXE",
	website = "https://www.syslinux.org/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "H. Peter Anvin and the Syslinux contributors",
		website = "https://www.syslinux.org/",
	},
	bins = {
		"extlinux",
		"gethostip",
		"isohybrid",
		"keytab-lilo",
		"lss16toppm",
		"md5pass",
		"memdiskfind",
		"mkdiskimage",
		"ppmtolss16",
		"pxelinux-options",
		"sha1pass",
		"syslinux",
		"syslinux-install_update",
		"syslinux2ansi",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "syslinux" },
		hints = { dnf = "syslinux", pacman = "syslinux" },
	},
	tags = { "c", "bootloader", "boot" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/gcc",
					"zoi:@core/git",
					"zoi:@core/make",
					"zoi:@core/nasm",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		-- Arch Linux's optional dependencies, except perl-digest-sha1 (for
		-- sha1pass in Arch's list): sha1pass uses Digest::SHA, which is
		-- part of Perl, not Digest::SHA1.
		optional = {
			"zoi:@core/perl/crypt-passwdmd5: For md5pass",
			"zoi:@core/mtools: For mkdiskimage and syslinux on FAT images",
			"zoi:@core/gptfdisk: For GPT support",
			"zoi:@core/util-linux: For isohybrid",
			"zoi:@core/efibootmgr: For EFI support",
			"zoi:@core/dosfstools: For EFI support",
		},
	},
	-- md5pass, run by test() (as is sha1pass)
	test = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/crypt-passwdmd5",
		},
	},
})

-- As Arch Linux's syslinux.install: point to the setup instructions.
hooks({
	post_install = {
		[[
		if [ -d /sys/firmware/efi ]; then
			echo " => For setting up Syslinux EFI follow"
			echo "    https://wiki.archlinux.org/index.php/Syslinux#UEFI_Systems"
			echo " => The syslinux-install_update script does not currently support EFI install"
		elif [ ! -f /boot/syslinux/SYSLINUX_AUTOUPDATE ]; then
			echo " => For setting up Syslinux BIOS using the syslinux-install_update script follow"
			echo "    https://wiki.archlinux.org/index.php/Syslinux#Automatic_Install"
		fi
		]],
	},
	post_upgrade = {
		[[
		if [ -d /sys/firmware/efi ]; then
			echo " => For setting up Syslinux EFI follow"
			echo "    https://wiki.archlinux.org/index.php/Syslinux#UEFI_Systems"
			echo " => The syslinux-install_update script does not currently support EFI install"
		elif [ ! -f /boot/syslinux/SYSLINUX_AUTOUPDATE ]; then
			echo " => For setting up Syslinux BIOS using the syslinux-install_update script follow"
			echo "    https://wiki.archlinux.org/index.php/Syslinux#Automatic_Install"
		fi
		]],
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { COMMIT = commit } }

function prepare()
	cmd(
		[[
		# Arch's source, then upstream's own server, each tried twice. The
		# commit check below is the trust anchor, whichever one answers.
		for url in \
			https://repo.or.cz/syslinux.git \
			https://git.zytor.com/syslinux/syslinux.git \
			https://repo.or.cz/syslinux.git \
			https://git.zytor.com/syslinux/syslinux.git; do
			git clone "$url" syslinux && break
			rm -rf syslinux
		done
		cd syslinux
		git -c advice.detachedHead=false checkout "$COMMIT"
		test "$(git rev-parse HEAD)" = "$COMMIT"

		# The gnu-efi submodule, over HTTPS (upstream records a git:// URL,
		# which build hosts may not reach).
		git submodule init
		git config submodule.gnu-efi.url https://git.code.sf.net/p/gnu-efi/code
		git submodule update

		# As Arch Linux: revert upstream commit 458a5413, then apply its
		# patches (build fixes for current toolchains, the gfxboot menu
		# label and reproducible builds). The gnu-efi patches Arch keeps
		# commented out are not shipped.
		git -c user.name=zoi -c user.email=zoi@localhost \
			revert -n 458a54133ecdf1685c02294d812cb562fe7bf4c3
		patches="$PKGLUADIR/patches"
		patch -Np1 -i "$patches/0002-gfxboot-menu-label.patch"
		patch -Np1 -i "$patches/0017-single-load-segment.patch"
		patch -Np1 -i "$patches/0016-strip-gnu-property.patch"
		patch -Np1 -i "$patches/0018-prevent-pow-optimization.patch"
		patch -Np1 -i "$patches/0025-reproducible-build.patch"
		patch -Np1 -i "$patches/0005-Workaround-multiple-definition-of-symbol-errors.patch"
		patch -Np1 -i "$patches/0006-Replace-builtin-strlen-that-appears-to-get-optimized.patch"
		patch -Np1 -i "$patches/0026-add-missing-include.patch"
		patch -Np1 -i "$patches/0027-use-correct-type-for-size.patch"

		# Show the EFI build output, as Arch Linux.
		sed 's|> /dev/null 2>&1||' -i efi/check-gnu-efi.sh
		# No debug and development flags, to keep the boot loaders small.
		truncate --size 0 mk/devel.mk
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD: no distribution compiler flags (the EFI and
	-- com32 code does not build with them), a serial make, and the BIOS and
	-- 64-bit EFI targets. Not the 32-bit EFI one, which needs a 32-bit glibc
	-- Parlex does not build; and, as Gentoo, without UPX, which only packs
	-- the DOS installer (removed below).
	cmd(
		[[
		cd syslinux
		unset CFLAGS CXXFLAGS CPPFLAGS MAKEFLAGS
		export LDFLAGS=--no-dynamic-linker
		export EXTRA_CFLAGS=-fno-PIE
		make -j1 PYTHON=python UPX=false bios efi64
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd syslinux
		unset MAKEFLAGS
		make -j1 UPX=false bios efi64 install \
			INSTALLROOT="$ROOT" \
			SBINDIR=/usr/bin \
			MANDIR=/usr/share/man \
			AUXDIR=/usr/lib/syslinux

		rm -r "$ROOT"/usr/lib/syslinux/com32 "$ROOT"/usr/lib/syslinux/dosutil "$ROOT"/usr/lib/syslinux/syslinux.com
		install -d "$ROOT/usr/share/doc"
		cp -ar doc "$ROOT/usr/share/doc/syslinux"

		# The BIOS boot loader files, where syslinux-install_update looks.
		install -d "$ROOT/usr/lib/syslinux/bios"
		mv "$ROOT"/usr/lib/syslinux/*.bin "$ROOT"/usr/lib/syslinux/*.c32 \
			"$ROOT"/usr/lib/syslinux/*.0 "$ROOT"/usr/lib/syslinux/memdisk \
			"$ROOT/usr/lib/syslinux/bios"

		install -Dm644 "$PKGLUADIR/files/syslinux.cfg" "$ROOT/usr/share/syslinux/syslinux.cfg"
		install -Dm755 "$PKGLUADIR/files/syslinux-install_update" "$ROOT/usr/bin/syslinux-install_update"
	]],
		opts
	)

	-- Arch Linux's pacman hook: syslinux-install_update -s refreshes the
	-- installed boot loader on upgrade where /boot/syslinux/SYSLINUX_AUTOUPDATE
	-- asks for it.
	zcp("${pkgluadir}/hooks/syslinux-update.hook.yaml", "${pkgstore}/hooks/syslinux-update.hook.yaml")
	zlicense("syslinux/COPYING")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/syslinux" --version
		test -f "$ROOT/usr/lib/syslinux/bios/ldlinux.c32"
		test -f "$ROOT/usr/lib/syslinux/efi64/syslinux.efi"
		# The MBR boot code fits the 440 bytes before the partition table.
		for m in mbr gptmbr; do
			size="$(stat -c %s "$ROOT/usr/lib/syslinux/bios/$m.bin")"
			test "$size" -gt 0 && test "$size" -le 440
		done
		test -x "$ROOT/usr/bin/extlinux"
		bash -n "$ROOT/usr/bin/syslinux-install_update"
		# The password hashers (md5pass with its optional Perl module).
		perl "$ROOT/usr/bin/md5pass" zoi saltsalt | grep -q '^\$1\$saltsalt\$'
		perl "$ROOT/usr/bin/sha1pass" zoi saltsalt | grep -q '^\$4\$saltsalt\$'
	]],
		opts
	)
	return true
end
