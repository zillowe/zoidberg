local version = ZOI.VERSION or "2.16"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"a6b3fd592cc6458bb3796fb0b197ff10fed4ed746a51f50705af5761fdde235981f871bb42b831522ec5a274aa67e9c94a98383302ebd2dcf0b195d6e3126978"
-- Release signing key (Leonardo Sandoval), GRUB release manager; listed as a
-- valid key by Arch Linux and Gentoo.
local signing_key = "DFB62CC1A987E6C76EBF8143916EC0708CDFDDFD"
-- GNU Unifont, from which the build makes GRUB's fonts (unicode.pf2,
-- ascii.pf2, euro.pf2), as Arch Linux does. grub-mkrescue needs
-- unicode.pf2. Signed by Paul Hardy, Unifont's maintainer.
local unifont_version = "18.0.02"
local unifont_sha512 =
	"d76cb8348862f731c1d94d64045aa9fb56b1358b27c6190d332bb5f13df9024a6b5f2ee86a27cdc72cde85b740b9fb772e5e4beccf8003167b61a068fb13ed2b"
local unifont_signing_key = "95D2E9AB8740D8046387FD151A09227B1F435A33"

-- As Arch Linux builds it: BIOS and both EFI platforms, Arch's patches
-- (here with Parlex's initramfs names), its backport, the fonts from
-- Unifont, and grub-mount. Arch runs no tests; test() runs upstream's tests
-- that work without qemu or root (see there).

metadata({
	name = "grub",
	repo = "core",
	version = version,
	revision = "10",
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
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "grub-install" },
		hints = { pacman = "grub" },
	},
	backup = {
		"${usrroot}/etc/default/grub",
		"${usrroot}/etc/grub.d/40_custom",
	},
	tags = { "c", "bootloader", "boot" },
	sources = {
		-- GRUB moved to freedesktop.org; releases from 2.16 on are published
		-- there as generic package assets, no longer on ftp.gnu.org.
		{
			url = "https://gitlab.freedesktop.org/api/v4/projects/26558/packages/generic/source-assets/grub-"
				.. version
				.. "/grub-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/unifont/unifont-" .. unifont_version .. "/unifont-" .. unifont_version .. ".bdf.gz",
				"https://ftp.gnu.org/gnu/unifont/unifont-" .. unifont_version .. "/unifont-" .. unifont_version .. ".bdf.gz",
			},
			sha512 = unifont_sha512,
			sig = ".sig",
			keys = { unifont_signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/diffutils",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/flex",
					"zoi:@core/freetype2",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/help2man",
					"zoi:@core/libusb",
					"zoi:@core/make",
					"zoi:@core/patch",
					-- configure finds freetype2 (grub-mkfont, the fonts)
					-- and fuse3 (grub-mount) through pkg-config.
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/texinfo",
					"zoi:@core/xz",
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

local src = "grub-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			gzip -cd "unifont-$UNIFONT_VER.bdf.gz" > unifont.bdf
			cd "$SRC"
			# Arch Linux's patches: GRUB_COLOR_* in grub-mkconfig, Parlex's
			# initramfs images found by 10_linux, and drop-ins for
			# /etc/default/grub.
			patch -Np1 -i "$PKGLUADIR/patches/0001-00_header-add-GRUB_COLOR_-variables.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0002-10_linux-detect-parlex-initramfs.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0003-support-dropins-for-default-configuration.patch"
			# Arch Linux's backport (upstream 88eb5db3): grub-editenv finds the
			# btrfs environment block however the default path is spelled.
			patch -Np1 -i "$PKGLUADIR/patches/0004-grub-editenv-canonicalize-path-for-default-grubenv-probe.patch"
			# As Arch Linux (FS#33393).
			sed -i 's|GNU/Linux|Linux|' util/grub.d/10_linux.in
		]],
			{ SRC = src, UNIFONT_VER = unifont_version }
		)
	end)
end

function build()
	-- As in Arch Linux's PKGBUILD, GRUB is built once per platform, each in
	-- its own copy of the sources: i386-pc (BIOS), i386-efi and x86_64-efi.
	-- The target images are freestanding, so the i386 builds need no 32-bit
	-- (multilib) libraries. Arch appends each platform's options to one
	-- list, so later options win; the options below are the resulting ones.
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"

			# The patches only touch scripts and a tool; keep make from
			# regenerating the shipped build system. Touch them in dependency
			# order (inputs first) so each is newer than what it is generated
			# from.
			find . -type f -name aclocal.m4 -exec touch {} +
			sleep 1
			find . -type f -name configure -exec touch {} +
			sleep 1
			find . -type f \( -name "config*.h.in" -o -name "config.hin" -o -name "configh.in" -o -name "Makefile.in" \) -exec touch {} +
			cd ..

			# The fonts are named explicitly: grub-mkrescue needs unicode.pf2.
			# GRUB does not stop when a font is missing, so test() checks the
			# fonts were built. The starfield theme (Arch Linux builds it,
			# with DejaVu fonts) is left out: Parlex's menus are plain.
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
				--enable-grub-mkfont
				--disable-grub-themes
				--enable-grub-mount
				--with-unifont="$PWD/unifont.bdf"
			)

			for i in i386-pc i386-efi x86_64-efi; do
				# As Arch Linux: GRUB chooses its own flags for the target
				# images.
				unset CFLAGS
				# Keep the timestamps set above.
				rm -rf "grub-$i"
				cp -a "$SRC" "grub-$i"
				cd "grub-$i"
				case "$i" in
					i386-pc) _platform_options=(--enable-efiemu --with-platform=pc --target=i386) ;;
					i386-efi) _platform_options=(--disable-efiemu --with-platform=efi --target=i386) ;;
					x86_64-efi) _platform_options=(--disable-efiemu --with-platform=efi --target=x86_64) ;;
				esac
				./configure "${_configure_options[@]}" "${_platform_options[@]}"
				if [ "$i" = "x86_64-efi" ]; then
					# Translations and documentation come from this build
					# only; the po directory does not build in parallel.
					make -j1 po/
				else
					sed -i -e 's#po docs##' Makefile
				fi
				make -j"$(nproc)"
				cd ..
			done
		]],
			{ SRC = src }
		)
	end)
end

function package()
	-- x86_64-efi is installed last, as in Arch Linux, so its host tools are
	-- the ones shipped. The gdb debugging helpers and the unrelocated
	-- module/kernel images are removed, as Arch Linux does.
	sh.run(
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
		{ VER = version }
	)

	zlicense(src .. "/COPYING")
	-- files/grub.default and files/sbat.csv come from Arch Linux's grub
	-- package, distributed under 0BSD.
	zlicense("${pkgluadir}/files/LICENSE.0BSD", "LICENSE.0BSD")
end

-- Upstream's tests that run on the build machine itself: the unit tests and
-- the script checker's tests. The rest boot GRUB in qemu or mount file
-- systems, which needs root; Arch Linux runs no tests at all.
local host_tests = {
	"example_unit_test",
	"printf_test",
	"date_test",
	"priority_queue_unit_test",
	"fdt_unit_test",
	"loadenv_unit_test",
	"image_unit_test",
	"cmp_test",
	"tpcm_unit_test",
	"example_scripted_test",
	"grub_script_blanklines",
	"grub_script_final_semicolon",
	"grub_script_dollar",
	"grub_script_no_commands",
}

function test()
	sh.run([[make -C grub-x86_64-efi check TESTS="$TESTS"]], { TESTS = table.concat(host_tests, " ") })

	-- Then the staged tools and images: the fonts (grub-mkrescue fails
	-- without unicode.pf2), BIOS and EFI boot images made with grub-mkimage
	-- from the staged modules, an environment block, and the script checker.
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		B="$ROOT/usr/bin"
		L="$ROOT/usr/lib/grub"
		test -s "$ROOT/usr/share/grub/unicode.pf2"
		test -s "$ROOT/usr/share/grub/ascii.pf2"
		test -s "$ROOT/usr/share/grub/euro.pf2"
		test -x "$B/grub-mount"
		test -x "$B/grub-mkconfig"
		test -f "$L/i386-pc/boot.img"
		test -f "$L/i386-efi/normal.mod"
		"$B/grub-mkimage" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/grub-test.XXXXXX")"
		cd "$w"
		"$B/grub-mkimage" -d "$L/x86_64-efi" -O x86_64-efi -p /boot/grub -o bootx64.efi part_gpt fat normal linux
		test "$(head -c 2 bootx64.efi)" = MZ
		"$B/grub-mkimage" -d "$L/i386-efi" -O i386-efi -p /boot/grub -o bootia32.efi part_gpt fat normal
		test "$(head -c 2 bootia32.efi)" = MZ
		"$B/grub-mkimage" -d "$L/i386-pc" -O i386-pc -p /boot/grub -o core.img biosdisk part_msdos ext2
		test -s core.img
		"$B/grub-editenv" grubenv create
		"$B/grub-editenv" grubenv set saved_entry=zoi
		"$B/grub-editenv" grubenv list | grep -qx 'saved_entry=zoi'
		test "$(stat -c %s grubenv)" = 1024
		printf 'if [ -n "$a" ]; then\n  echo yes\nfi\n' > ok.cfg
		"$B/grub-script-check" ok.cfg
		printf 'if [ -n "$a" ]; then\n  echo yes\n' > bad.cfg
		if "$B/grub-script-check" bad.cfg 2>/dev/null; then exit 1; fi
		cd - >/dev/null
		rm -rf "$w"
	]], { VER = version })
	return true
end
