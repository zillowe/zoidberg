local version = ZOI.VERSION or "2.42.4"
local once = REQUIRE("once")
local sha512 = "3aea9ebd835b353e0c73356f0e4543ba4c3ad448e4f50a386c35cfaac81cbf45425b1a6c7552ed5673580acf2b58f8af2792f5b3019ffe478edd77c7ebf444dc"
-- Release signing key (Karel Zak), from upstream's published keys.
local signing_key = "B0C64D14301CC6EFAEDF60E4E4B71D5EEC39C284"

metadata({
	name = "util-linux",
	repo = "core",
	version = version,
	revision = "13",
	debug = { sub_package = true },
	description = "Miscellaneous system utilities for Linux",
	website = "https://github.com/util-linux/util-linux",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later AND BSD-2-Clause AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Karel Zak and others",
		website = "https://github.com/util-linux/util-linux",
	},
	bins = {
		"addpart",
		"agetty",
		"blkdiscard",
		"blkid",
		"blkzone",
		"blockdev",
		"cal",
		"cfdisk",
		"chcpu",
		"chfn",
		"chmem",
		"chsh",
		"col",
		"colcrt",
		"colrm",
		"column",
		"ctrlaltdel",
		"delpart",
		"dmesg",
		"eject",
		"fallocate",
		"fdisk",
		"fincore",
		"findfs",
		"findmnt",
		"flock",
		"fsck",
		"fsck.cramfs",
		"fsck.minix",
		"fsfreeze",
		"fstrim",
		"getopt",
		"hexdump",
		"hwclock",
		"ionice",
		"ipcmk",
		"ipcrm",
		"ipcs",
		"irqtop",
		"isosize",
		"kill",
		"last",
		"ldattach",
		"logger",
		"login",
		"look",
		"losetup",
		"lsblk",
		"lscpu",
		"lsipc",
		"lslocks",
		"lslogins",
		"lsmem",
		"lsns",
		"mcookie",
		"mesg",
		"mkfs",
		"mkfs.bfs",
		"mkfs.cramfs",
		"mkfs.minix",
		"mkswap",
		"more",
		"mount",
		"mountpoint",
		"namei",
		"newgrp",
		"nologin",
		"nsenter",
		"partx",
		"pivot_root",
		"prlimit",
		"readprofile",
		"rename",
		"renice",
		"resizepart",
		"rev",
		"rfkill",
		"rtcwake",
		"runuser",
		"script",
		"scriptlive",
		"scriptreplay",
		"setarch",
		"setpriv",
		"setsid",
		"setterm",
		"sfdisk",
		"su",
		"swaplabel",
		"swapoff",
		"swapon",
		"switch_root",
		"taskset",
		"uclampset",
		"ul",
		"umount",
		"unshare",
		"utmpdump",
		"uuidd",
		"uuidgen",
		"uuidparse",
		"waitpid",
		"wall",
		"wdctl",
		"whereis",
		"wipefs",
		"write",
		"zramctl",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		libs = {},
		python = {},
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
			commands = { "su" },
			hints = { dnf = "util-linux", pacman = "util-linux" },
		},
		libs = {
			libs = {
				"libblkid.so.1",
				"libfdisk.so.1",
				"liblastlog2.so.2",
				"libmount.so.1",
				"libsmartcols.so.1",
				"libuuid.so.1",
			},
			hints = { dnf = "libblkid libfdisk liblastlog2 libmount libsmartcols libuuid" },
		},
	},
	sub_packages = { "main", "libs", "python" },
	main_subs = { "main" },
	backup = {
		"${usrroot}/etc/pam.d/chfn",
		"${usrroot}/etc/pam.d/chsh",
		"${usrroot}/etc/pam.d/login",
		"${usrroot}/etc/pam.d/remote",
		"${usrroot}/etc/pam.d/runuser",
		"${usrroot}/etc/pam.d/runuser-l",
		"${usrroot}/etc/pam.d/su",
		"${usrroot}/etc/pam.d/su-l",
	},
	tags = { "c", "cli", "library", "system" },
	sources = {
		-- kernel.org signs the uncompressed tar.
		{
			url = {
				"https://cdn.kernel.org/pub/linux/utils/util-linux/v" .. (version:match("^(%d+%.%d+)")) .. "/util-linux-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/linux/utils/util-linux/v" .. (version:match("^(%d+%.%d+)")) .. "/util-linux-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/utils/util-linux/v" .. (version:match("^(%d+%.%d+)")) .. "/util-linux-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://cdn.kernel.org/pub/linux/utils/util-linux/v" .. (version:match("^(%d+%.%d+)")) .. "/util-linux-" .. version .. ".tar.sign",
				"https://www.kernel.org/pub/linux/utils/util-linux/v" .. (version:match("^(%d+%.%d+)")) .. "/util-linux-" .. version .. ".tar.sign",
				"https://mirrors.kernel.org/pub/linux/utils/util-linux/v" .. (version:match("^(%d+%.%d+)")) .. "/util-linux-" .. version .. ".tar.sign",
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
					"zoi:@core/asciidoctor",
					"zoi:@core/bison",
					"zoi:@core/cryptsetup:dev",
					"zoi:@core/diffutils",
					"zoi:@core/file",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libcap-ng",
					"zoi:@core/libeconf",
					"zoi:@core/libselinux",
					"zoi:@core/libuser",
					"zoi:@core/libutempter",
					"zoi:@core/libxcrypt",
					"zoi:@core/meson",
					"zoi:@core/ncurses",
					"zoi:@core/ninja",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/po4a",
					"zoi:@core/python",
					"zoi:@core/readline",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/file",
					"zoi:@core/glibc",
					"zoi:@core/libcap-ng",
					-- login, su, runuser, newgrp, ... (login.defs)
					"zoi:@core/libeconf",
					"zoi:@core/libselinux",
					-- chfn, chsh
					"zoi:@core/libuser",
					-- script
					"zoi:@core/libutempter",
					"zoi:@core/libxcrypt",
					"zoi:@core/ncurses",
					"zoi:@core/pam",
					"zoi:@core/readline",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libselinux",
					"zoi:@core/sqlite",
				},
			},
			-- pylibmount links libpython (meson `embed: true`). Arch ships it
			-- in util-linux-libs with python optional; it is split out here so
			-- libs (which python itself needs for libuuid) does not depend on
			-- python.
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libselinux",
					"zoi:@core/python",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, SERIES = version:match("^(%d+%.%d+)") },
}

function build()
	-- Built once, for the three sub-packages' runs (a second meson setup
	-- of the same directory fails).
	--
	-- Arch's options, except three libraries Arch leaves out, as Fedora
	-- builds them: libeconf (login.defs and its drop-ins for login, su,
	-- runuser, newgrp, ...), libuser (chfn and chsh change accounts through
	-- it, and ask for the password) and libutempter (script records its
	-- sessions in utmp). libuser builds against glib2, which builds against
	-- util-linux:libs: a build cycle that the published packages resolve.
	once.run("built", function()
		cmd(
			[[
			meson setup "util-linux-$VER" build \
				--prefix=/usr \
				--buildtype=release \
				-Dfs-search-path=/usr/bin:/usr/local/bin \
				-Dlibuser=enabled \
				-Dlibutempter=enabled \
				-Dncurses=disabled \
				-Dncursesw=enabled \
				-Deconf=enabled \
				-Dselinux=enabled \
				-Dcryptsetup=enabled \
				-Dcryptsetup-dlopen=enabled \
				-Dbuild-chfn-chsh=enabled \
				-Dbuild-line=disabled \
				-Dbuild-mesg=enabled \
				-Dbuild-newgrp=enabled \
				-Dbuild-vipw=disabled \
				-Dbuild-write=enabled \
				-Dbuild-python=enabled

			meson compile -C build -j"$(nproc)"
		]],
			opts
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" or sub == "" then
		cmd(
			[[
			mkdir -p "$ROOT"/etc/pam.d "$ROOT"/usr/lib/{sysusers.d,udev/rules.d,systemd/system}

			DESTDIR="$ROOT" meson install -C build

			# Remove static libraries
			rm -f "$ROOT"/usr/lib/lib*.a

			# /usr/sbin is a symlink to bin on Parlex (merged /usr). Files recorded
			# under sbin would hide conflicts with packages using bin.
			if [ -d "$ROOT/usr/sbin" ] && [ ! -L "$ROOT/usr/sbin" ]; then
				mkdir -p "$ROOT/usr/bin"
				mv "$ROOT"/usr/sbin/* "$ROOT"/usr/bin/
				rmdir "$ROOT/usr/sbin"
			fi

			# Runtime libraries and headers go to the libs subpackage, the
			# libmount Python bindings to the python subpackage
			rm -rf "$ROOT"/usr/lib/lib*.so* "$ROOT"/usr/lib/pkgconfig "$ROOT"/usr/include "$ROOT"/usr/share/man/man3
			rm -rf "$ROOT"/usr/lib/python3*

			# Install PAM configurations
			install -m644 "${PKGLUADIR}/files/common.pam" "$ROOT/etc/pam.d/chfn"
			install -m644 "${PKGLUADIR}/files/common.pam" "$ROOT/etc/pam.d/chsh"
			install -m644 "${PKGLUADIR}/files/login.pam" "$ROOT/etc/pam.d/login"
			install -m644 "${PKGLUADIR}/files/remote.pam" "$ROOT/etc/pam.d/remote"
			install -m644 "${PKGLUADIR}/files/runuser.pam" "$ROOT/etc/pam.d/runuser"
			install -m644 "${PKGLUADIR}/files/runuser.pam" "$ROOT/etc/pam.d/runuser-l"
			install -m644 "${PKGLUADIR}/files/su.pam" "$ROOT/etc/pam.d/su"
			install -m644 "${PKGLUADIR}/files/su.pam" "$ROOT/etc/pam.d/su-l"

			# System integration files
			install -m644 "${PKGLUADIR}/files/util-linux.sysusers" "$ROOT/usr/lib/sysusers.d/util-linux.conf"
			install -m644 "${PKGLUADIR}/files/60-rfkill.rules" "$ROOT/usr/lib/udev/rules.d/60-rfkill.rules"
			install -m644 "${PKGLUADIR}/files/rfkill-unblock_.service" "$ROOT/usr/lib/systemd/system/rfkill-unblock@.service"
			install -m644 "${PKGLUADIR}/files/rfkill-block_.service" "$ROOT/usr/lib/systemd/system/rfkill-block@.service"
		]],
			opts
		)
	elseif sub == "libs" then
		cmd(
			[[
			mkdir -p "$ROOT"/usr/lib "$ROOT"/usr/share/man

			# Install into a scratch root and keep only the libraries, so this
			# does not depend on the main sub-package having been built first.
			TMP_DIR="$(mktemp -d)"
			DESTDIR="$TMP_DIR" meson install -C build --quiet
			cp -a "$TMP_DIR"/usr/lib/lib*.so* "$ROOT"/usr/lib/
			cp -a "$TMP_DIR"/usr/lib/pkgconfig "$ROOT"/usr/lib/
			cp -a "$TMP_DIR"/usr/include "$ROOT"/usr/
			if [ -d "$TMP_DIR"/usr/share/man/man3 ]; then
				cp -a "$TMP_DIR"/usr/share/man/man3 "$ROOT"/usr/share/man/
			fi
			rm -rf "$TMP_DIR"
		]],
			opts
		)
	elseif sub == "python" then
		cmd(
			[[
			mkdir -p "$ROOT"/usr/lib

			# Install into a scratch root and keep only the libmount bindings.
			TMP_DIR="$(mktemp -d)"
			DESTDIR="$TMP_DIR" meson install -C build --quiet
			cp -a "$TMP_DIR"/usr/lib/python3* "$ROOT"/usr/lib/
			rm -rf "$TMP_DIR"
		]],
			opts
		)
	end

	-- Every sub-package carries the upstream license texts.
	local src = "util-linux-" .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/README.licensing")
	zlicense(src .. "/Documentation/licenses")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "libs" then
		cmd(
			[[
			for lib in blkid fdisk lastlog2 mount smartcols uuid; do
				test -e "$ROOT/usr/lib/lib$lib.so"
				test "$(PKG_CONFIG_PATH="$ROOT/usr/lib/pkgconfig" pkg-config --modversion "$lib" | cut -d. -f1)" -ge 2
			done
		]],
			opts
		)
		return true
	elseif sub == "python" then
		cmd(
			[[
			export LD_LIBRARY_PATH="$PWD/build/libblkid:$PWD/build/libfdisk:$PWD/build/liblastlog2:$PWD/build/libmount:$PWD/build/libsmartcols:$PWD/build/libuuid"
			PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$(echo "$ROOT"/usr/lib/python3*/site-packages)" python3 -c '
import libmount
assert libmount.__file__.startswith("'"$ROOT"'")
assert libmount.Fs().source is None'
		]],
			opts
		)
		return true
	end

	-- Upstream's test suite from the build directory, as Arch Linux's
	-- check() runs it, as a user: there the tests excluded here skip
	-- themselves. For root in the build's sandbox they fail, because it has
	-- no loop devices (lsfd/mkfds-ro-block-device, mount/fallback), hardware
	-- clock (hwclock/show) or real-time scheduling (chrt/chrt), and ignores
	-- setuid bits (misc/canonicalize); mount/special expects mount helpers
	-- in /sbin, not in the /usr/bin of -Dfs-search-path.
	-- Then the libraries Arch leaves out are linked, and a few staged tools
	-- run on known input, with the built libraries.
	cmd(
		[[
		exclude=""
		if [ "$(id -u)" = 0 ]; then
			exclude="chrt/chrt hwclock/show lsfd/mkfds-ro-block-device misc/canonicalize mount/fallback mount/special"
		fi
		(cd build && "../util-linux-$VER/tests/run.sh" --show-diff --exclude="$exclude")
		export LD_LIBRARY_PATH="$PWD/build/libblkid:$PWD/build/libfdisk:$PWD/build/liblastlog2:$PWD/build/libmount:$PWD/build/libsmartcols:$PWD/build/libuuid"
		B="$ROOT/usr/bin"
		"$B/lsblk" --version | grep -qF "$VER"
		readelf -d "$B/login" | grep -F 'libeconf.so'
		readelf -d "$B/chfn" | grep -F 'libuser.so'
		readelf -d "$B/script" | grep -F 'libutempter.so'
		"$B/uuidgen" | grep -Eqx '[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}'
		test "$("$B/getopt" -o ab: -l zoi: -- -a -b x --zoi berg rest)" = " -a -b 'x' --zoi 'berg' -- 'rest'"
		test "$(printf 'a bb\nccc d\n' | "$B/column" -t)" = "$(printf 'a    bb\nccc  d')"
		test "$(printf 'zoi' | "$B/hexdump" -v -e '1/1 "%02x"')" = 7a6f69
	]],
		opts
	)
	return true
end
