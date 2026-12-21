local version = ZOI.VERSION or "1.47.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"c316ce38d73786fb45b3728cd31991fe81b14a1e61dae645f3471c3f35983c4394e4606b47194c3e607897b7ae5a5ef1d376adb204383afa8c4219db8617d970"
-- Release signing key (Theodore Ts'o), matches Arch's validpgpkeys.
local signing_key = "3AB057B7E78D945C8C5591FBD36F769BC11804F0"

-- As Arch Linux builds it: libuuid and libblkid from util-linux, no fsck
-- wrapper or uuidd, and fuse2fs (against fuse3) as its own sub-package,
-- Arch's fuse2fs. Upstream's test suite runs as Rocky Linux runs it.
-- Rocky's patches are a RHEL-only default (no metadata_csum and
-- orphan_file) and a big-endian debugfs fix; neither applies. One package
-- besides fuse2fs, as Arch: Rocky splits its libraries.

metadata({
	name = "e2fsprogs",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Ext2/3/4 filesystem utilities",
	website = "https://e2fsprogs.sourceforge.net",
	license = "GPL-2.0-only AND LGPL-2.0-only AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Theodore Ts'o",
		website = "https://e2fsprogs.sourceforge.net",
	},
	bins = {
		"badblocks",
		"chattr",
		"compile_et",
		"debugfs",
		"dumpe2fs",
		"e2freefrag",
		"e2fsck",
		"e2image",
		"e2label",
		"e2mmpstatus",
		"e2scrub",
		"e2scrub_all",
		"e2undo",
		"e4crypt",
		"e4defrag",
		"filefrag",
		"fsck.ext2",
		"fsck.ext3",
		"fsck.ext4",
		"logsave",
		"lsattr",
		"mk_cmds",
		"mke2fs",
		"mkfs.ext2",
		"mkfs.ext3",
		"mkfs.ext4",
		"mklost+found",
		"resize2fs",
		"tune2fs",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		fuse2fs = { "fuse2fs" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libcom_err.so.2", "libe2p.so.2", "libext2fs.so.2", "libss.so.2" },
			hints = { dnf = "libcom_err e2fsprogs-libs libss", pacman = "e2fsprogs" },
		},
		fuse2fs = {
			commands = { "fuse2fs" },
			hints = { dnf = "e2fsprogs" },
		},
	},
	-- fuse2fs: the ext2/3/4 FUSE driver, Arch's fuse2fs.
	sub_packages = { "main", "fuse2fs" },
	main_subs = { "main" },
	backup = {
		"${usrroot}/etc/mke2fs.conf",
		"${usrroot}/etc/e2scrub.conf",
	},
	tags = { "c", "cli", "filesystem", "ext4" },
	sources = {
		{
			url = {
				"https://cdn.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v" .. version .. "/e2fsprogs-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v" .. version .. "/e2fsprogs-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v" .. version .. "/e2fsprogs-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://cdn.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v" .. version .. "/e2fsprogs-" .. version .. ".tar.sign",
				"https://www.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v" .. version .. "/e2fsprogs-" .. version .. ".tar.sign",
				"https://mirrors.kernel.org/pub/linux/kernel/people/tytso/e2fsprogs/v" .. version .. "/e2fsprogs-" .. version .. ".tar.sign",
			},
			sig_decompressed = true,
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/tar",
					"zoi:@core/util-linux",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/util-linux:libs",
				},
			},
			fuse2fs = {
				required = {
					"zoi:@core/e2fsprogs",
					"zoi:@core/fuse3",
					"zoi:@core/glibc",
				},
			},
		},
	},
})

local src = "e2fsprogs-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: no SysV init.d script.
		sh.run([[sed -i '/init\.d/s|^|#|' "$SRC/misc/Makefile.in"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--with-root-prefix=",
			"--libdir=/usr/lib",
			"--libexecdir=/usr/lib",
			"--sbindir=/usr/bin",
			"--enable-elf-shlibs",
			"--disable-fsck",
			"--disable-uuidd",
			"--disable-libuuid",
			"--disable-libblkid",
		})
		autotools.make(src)
		-- Fail here, not in package(), if configure did not find fuse3.
		sh.run([[test -x "$SRC/misc/fuse2fs"]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		-- Installed serially, as Arch Linux (unset MAKEFLAGS).
		sh.run(
			[[
			make -C "$SRC" -j1 DESTDIR="$ROOT" install install-libs
			sed -i -e 's/^AWK=.*/AWK=awk/' "$ROOT/usr/bin/compile_et"
			# No references to the build directory.
			sed -i -e 's#^DIR=.*#DIR="/usr/share/ss"#' "$ROOT/usr/bin/mk_cmds"
			sed -i -e 's#^DIR=.*#DIR="/usr/share/et"#' "$ROOT/usr/bin/compile_et"
		]],
			{ SRC = src }
		)
		-- Static libraries with a shared counterpart, and fuse2fs (its own
		-- sub-package).
		files.remove({
			"usr/lib/libcom_err.a",
			"usr/lib/libe2p.a",
			"usr/lib/libext2fs.a",
			"usr/lib/libss.a",
			"usr/bin/fuse2fs",
			"usr/share/man/man1/fuse2fs.1",
		})
	elseif sub == "fuse2fs" then
		sh.run(
			[[
			install -Dm755 "$SRC/misc/fuse2fs" "$ROOT/usr/bin/fuse2fs"
			install -Dm644 "$SRC/misc/fuse2fs.1" "$ROOT/usr/share/man/man1/fuse2fs.1"
		]],
			{ SRC = src }
		)
	end
	zlicense(src .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "fuse2fs" then
		sh.run([[
			test -f "$ROOT/usr/share/man/man1/fuse2fs.1"
			"$ROOT/usr/bin/fuse2fs" --help 2>&1 | grep -q fuse2fs
		]])
	else
		-- Upstream's test suite, as Rocky Linux runs it (with the slower
		-- tests, fullcheck, and the failures printed). Then the staged
		-- tools make an ext4 image from a directory, check it and read a
		-- file back with debugfs.
		sh.run([[make -C "$SRC" PRINT_FAILED=yes fullcheck]], { SRC = src })
		sh.run([[
			test -e "$ROOT/usr/lib/libext2fs.so.2"
			test -f "$ROOT/usr/include/ext2fs/ext2fs.h"
			test -f "$ROOT/usr/lib/pkgconfig/ext2fs.pc"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export MKE2FS_CONFIG="$ROOT/etc/mke2fs.conf"
			b="$ROOT/usr/bin"
			w="$(mktemp -d "$PWD/e2fs-test.XXXXXX")"
			mkdir "$w/in"
			printf 'zoi\n' > "$w/in/hello.txt"
			truncate -s 16M "$w/fs.img"
			"$b/mke2fs" -q -F -t ext4 -d "$w/in" "$w/fs.img"
			"$b/e2fsck" -fn "$w/fs.img"
			"$b/dumpe2fs" -h "$w/fs.img" | grep -q '^Filesystem features:.*extent'
			test "$("$b/debugfs" -R 'cat /hello.txt' "$w/fs.img" 2>/dev/null)" = zoi
			rm -rf "$w"
		]])
	end
	return true
end
