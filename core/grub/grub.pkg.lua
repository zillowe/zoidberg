local version = ZOI.VERSION or "2.16"
local sha512 = "a6b3fd592cc6458bb3796fb0b197ff10fed4ed746a51f50705af5761fdde235981f871bb42b831522ec5a274aa67e9c94a98383302ebd2dcf0b195d6e3126978"
-- Release signing key (Leonardo Sandoval), GRUB release manager; listed as a
-- valid key by Arch Linux and Gentoo.
local signing_key = "DFB62CC1A987E6C76EBF8143916EC0708CDFDDFD"

metadata({
	name = "grub",
	repo = "core",
	version = version,
	revision = "7",
	-- GRUB's modules and kernel images are loaded and relocated by GRUB
	-- itself, which needs their symbols; only the host tools are stripped.
	debug = {
		sub_package = true,
		exclude = { "usr/lib/grub/**" },
	},
	description = "GNU GRand Unified Bootloader (2)",
	website = "https://www.gnu.org/software/grub/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = {
		"grub-bios-setup",
		"grub-editenv",
		"grub-file",
		"grub-fstest",
		"grub-glue-efi",
		"grub-install",
		"grub-kbdcomp",
		"grub-macbless",
		"grub-menulst2cfg",
		"grub-mkconfig",
		"grub-mkfont",
		"grub-mkimage",
		"grub-mklayout",
		"grub-mknetdir",
		"grub-mkpasswd-argon2",
		"grub-mkpasswd-pbkdf2",
		"grub-mkrelpath",
		"grub-mkrescue",
		"grub-mkstandalone",
		"grub-mount",
		"grub-ofpathname",
		"grub-probe",
		"grub-reboot",
		"grub-render-label",
		"grub-script-check",
		"grub-set-default",
		"grub-sparc64-setup",
		"grub-syslinux2cfg",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	backup = {
		"${usrroot}/etc/default/grub",
		"${usrroot}/etc/grub.d/40_custom",
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"pacman:bison",
					"pacman:curl",
					"pacman:diffutils",
					"pacman:device-mapper",
					"pacman:flex",
					"pacman:freetype2",
					"pacman:fuse3",
					"pacman:gcc",
					"pacman:gettext",
					"pacman:help2man",
					"pacman:libusb",
					"pacman:make",
					"pacman:patch",
					"pacman:python",
					"pacman:texinfo",
					"pacman:ttf-dejavu",
					"pacman:xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/xz",
		},
	},
})

hooks({
	post_install = {
		[[
		echo ":: Install your bootloader and generate configuration with:"
		echo "     # grub-install /dev/sdX (or --target=x86_64-efi --efi-directory=/boot)"
		echo "     # grub-mkconfig -o /boot/grub/grub.cfg"
		]],
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "grub-" .. version .. ".tar.xz"
	-- GRUB moved to freedesktop.org; releases from 2.16 on are published
	-- there as generic package assets, no longer on ftp.gnu.org.
	cmd(
		[[
		fetch() {
			for base in \
				"https://gitlab.freedesktop.org/api/v4/projects/26558/packages/generic/source-assets/grub-$VER"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "grub-$VER.tar.xz"
		fetch "grub-$VER.tar.xz.sig"
		echo "$SHA512  grub-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd(
		[[
		tar -xf "grub-$VER.tar.xz"
		cd "grub-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-00_header-add-GRUB_COLOR_-variables.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0002-10_linux-detect-parlex-initramfs.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0003-support-dropins-for-default-configuration.patch"

		sed -i 's|GNU/Linux|Linux|' util/grub.d/10_linux.in
	]],
		opts
	)
end

function build()
	-- build() runs again for every sub-package in the same build directory;
	-- the first run builds everything, the later ones have nothing to do.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	-- As in Arch Linux's PKGBUILD, GRUB is built once per platform, each in
	-- its own copy of the sources: i386-pc (BIOS), i386-efi and x86_64-efi.
	-- The target images are freestanding, so the i386 builds need no 32-bit
	-- (multilib) libraries. Arch appends each platform's options to one
	-- list, so later options win; the options below are the resulting ones.
	cmd(
		[[
		cd "grub-$VER"

		# The patches only touch scripts; keep make from regenerating the
		# shipped build system.
		# Touch them in dependency order (inputs first) so each is newer
		# than what it is generated from.
		find . -type f -name aclocal.m4 -exec touch {} +
		sleep 1
		find . -type f -name configure -exec touch {} +
		sleep 1
		find . -type f \( -name "config*.h.in" -o -name "config.hin" -o -name "configh.in" -o -name "Makefile.in" \) -exec touch {} +
		cd ..

		_configure_options=(
			--prefix=/usr
			--bindir=/usr/bin
			--sbindir=/usr/bin
			--mandir=/usr/share/man
			--infodir=/usr/share/info
			--datarootdir=/usr/share
			--sysconfdir=/etc
			--program-prefix=""
			--with-bootdir=boot
			--with-grubdir=grub
			--enable-boot-time
			--enable-cache-stats
		)

		for i in i386-pc i386-efi x86_64-efi; do
			unset CFLAGS
			# Keep the timestamps set above.
			rm -rf "grub-$i"
			cp -a "grub-$VER" "grub-$i"
			cd "grub-$i"
			case "$i" in
				i386-pc) _platform_options=(--enable-efiemu --with-platform=pc --target=i386) ;;
				i386-efi) _platform_options=(--disable-efiemu --with-platform=efi --target=i386) ;;
				x86_64-efi) _platform_options=(--disable-efiemu --with-platform=efi --target=x86_64) ;;
			esac
			./configure "${_configure_options[@]}" "${_platform_options[@]}"
			if [ "$i" = "x86_64-efi" ]; then
				# Translations and documentation come from this build only;
				# the po directory does not build in parallel.
				make -j1 po/
			else
				sed -i -e 's#po docs##' Makefile
			fi
			make -j"$(nproc)"
			cd ..
		done
		touch "$BUILD_DIR/.zoi-built"
	]],
		opts
	)
end

function package()
	-- x86_64-efi is installed last, as in Arch Linux, so its host tools are
	-- the ones shipped. The gdb debugging helpers and the unrelocated
	-- module/kernel images are removed, as Arch Linux does.
	cmd(
		[[
		mkdir -p "$ROOT"/etc/default "$ROOT"/etc/grub.d "$ROOT"/boot/grub
		for i in i386-pc i386-efi x86_64-efi; do
			make -C "grub-$i" DESTDIR="$ROOT" bashcompletiondir="/usr/share/bash-completion/completions" install
			rm -f "$ROOT/usr/lib/grub/$i"/*.module
			rm -f "$ROOT/usr/lib/grub/$i"/*.image
			rm -f "$ROOT/usr/lib/grub/$i"/{kernel.exec,gdb_grub,gmodule.pl}
		done

		install -m644 "${PKGLUADIR}/files/grub.default" "$ROOT"/etc/default/grub
		mkdir -p "$ROOT"/usr/share/grub
		sed -e "s/%PKGVER%/$VER/" < "${PKGLUADIR}/files/sbat.csv" > "$ROOT"/usr/share/grub/sbat.csv
		chmod 644 "$ROOT"/usr/share/grub/sbat.csv
	]],
		opts
	)

	zlicense("grub-" .. version .. "/COPYING")
	-- files/grub.default and files/sbat.csv come from Arch Linux's grub
	-- package, distributed under 0BSD.
	zlicense("${pkgluadir}/files/LICENSE.0BSD", "LICENSE.0BSD")
end

function test()
	-- grub-mkconfig loads its library from /usr/share/grub.
	cmd(
		[[
		test -x "$ROOT/usr/bin/grub-mkconfig"
		test -f "$ROOT/usr/lib/grub/i386-pc/boot.img"
		test -f "$ROOT/usr/lib/grub/i386-efi/normal.mod"
		test -f "$ROOT/usr/lib/grub/x86_64-efi/normal.mod"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/grub-mkimage" --version
	]],
		{ check = true }
	)
	return true
end
