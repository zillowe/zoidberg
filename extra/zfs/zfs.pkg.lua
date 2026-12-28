-- Version: always the same as zfs_version in @core/linux, which builds the
-- kernel modules (linux:zfs) from this release: update both together. A
-- release supports kernels up to the Linux-Maximum in its META file, so
-- @core/linux moves to a new series only once a release supports it.
local version = ZOI.VERSION or "2.4.5"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball: the sha512 is the one in Gentoo's Manifest
-- and Alpine Linux's APKBUILD, the sha256 the one upstream signs in the
-- release's zfs-<version>.sha256.asc. The tarball's own signature, by
-- "Tony Hutter (GPG key for signing ZFS releases)"
-- (4F3BA9AB6D1F8D683DC2DFB56AD860EED4598027), was checked with GnuPG when
-- the hashes were pinned; the key binds its identity with SHA-1, which
-- Zoi's policy refuses, so the source has no `sig`.
local sha512 =
	"d21eb5e33d9cdba18a2d26d4e0ee885faa95ac2f55a6d550ee9ca9050a64ef841e1e6c2b0cdd42beccb629e4fb2dfbdfe4322261741c8837a2e77cde2569ad1b"
local sha256 = "d67b9492c4457e0825fe9265e5a5fd4d7563b0d0a75ca91e5bcf9674f1d3dfec"

-- OpenZFS's programs and libraries, as the AUR's zfs-utils builds them: the
-- zfs and zpool commands, the event daemon, the systemd units and mount
-- generator, the udev rules and the dracut modules that start a system from
-- ZFS. The kernel modules are @core/linux's zfs sub-package, built with the
-- kernel and signed with its key, as Secure Boot needs.
--
-- Left out: the Python bindings (pyzfs), the PAM module, the System V init
-- scripts, the initramfs-tools hooks and upstream's test suite, which needs
-- the kernel modules loaded and disks to use.

metadata({
	name = "zfs",
	repo = "extra",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "OpenZFS file system and volume manager: programs and libraries",
	website = "https://openzfs.org/",
	git = "https://github.com/openzfs/zfs",
	license = "CDDL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenZFS contributors",
		website = "https://openzfs.org/",
	},
	bins = {
		"dbufstat",
		"fsck.zfs",
		"mount.zfs",
		"raidz_test",
		"zarcstat",
		"zarcsummary",
		"zdb",
		"zed",
		"zfs",
		"zfs_ids_to_path",
		"zgenhostid",
		"zhack",
		"zilstat",
		"zinject",
		"zpool",
		"zstream",
		"ztest",
		"zvol_wait",
	},
	backup = {
		"${usrroot}/etc/default/zfs",
		"${usrroot}/etc/zfs/zed.d/zed.rc",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "zfs", "zpool" },
		hints = { pacman = "zfs-utils", apt = "zfsutils-linux" },
	},
	tags = { "c", "cli", "filesystem", "storage", "raid" },
	sources = {
		{
			url = "https://github.com/openzfs/zfs/releases/download/zfs-" .. version .. "/zfs-" .. version .. ".tar.gz",
			sha512 = sha512,
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libaio",
					"zoi:@core/libtirpc",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					-- The statistics scripts' interpreter.
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/util-linux",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libtirpc",
			"zoi:@core/openssl",
			"zoi:@core/systemd:libs",
			"zoi:@core/util-linux:libs",
			"zoi:@core/zlib",
		},
		optional = {
			"zoi:@core/linux:zfs: the kernel modules for @core/linux (same version)",
			"zoi:@core/dracut: to start the system from ZFS",
			"zoi:@core/python: for zarcstat, zarcsummary and dbufstat",
		},
	},
})

local src = "zfs-" .. version

function prepare()
	-- A generic initramfs (dracut --no-hostonly, as the installer makes it)
	-- had no /etc/hostid: the system could not import the pool it was
	-- installed on. Ours; upstream does not have it yet.
	sh.run(
		[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-dracut-install-hostid-without-hostonly.patch"]],
		{ SRC = src }
	)
end

function build()
	once.run("built", function()
		-- Without vectorized loops, as the AUR's: the RAID-Z code brings
		-- its own (https://github.com/openzfs/zfs/issues/13605). The vendor
		-- only picks directories (/etc/default, bash's completions).
		sh.run(
			[[
			export CFLAGS="$CFLAGS -fno-tree-vectorize"
			export CXXFLAGS="$CXXFLAGS -fno-tree-vectorize"
			cd "$SRC"
			./configure --prefix=/usr \
				--sysconfdir=/etc \
				--localstatedir=/var \
				--libdir=/usr/lib \
				--libexecdir=/usr/lib \
				--sbindir=/usr/bin \
				--with-config=user \
				--with-dracutdir=/usr/lib/dracut \
				--with-mounthelperdir=/usr/bin \
				--with-python=python3 \
				--with-udevdir=/usr/lib/udev \
				--with-vendor=arch \
				--without-libunwind \
				--enable-systemd \
				--disable-pam \
				--disable-pyzfs \
				--disable-static \
				--disable-sysvinit
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		# Its only line is a comment: udev loads the modules when a disk
		# holds a pool, and zpool when it makes the first.
		rm -rf "$ROOT/usr/lib/modules-load.d"
		rm -rf "$ROOT/etc/init.d" "$ROOT/usr/share/initramfs-tools"
		# Upstream's test suite and its scripts; the compatibility lists
		# zpool reads stay.
		find "$ROOT/usr/share/zfs" -mindepth 1 -maxdepth 1 \
			! -name compatibility.d -exec rm -r {} +

		# udev makes /dev/zfs usable by everyone, as ZFS checks permissions
		# itself, but systemd-tmpfiles resets it to the module's own mode
		# (https://github.com/openzfs/zfs/issues/15146).
		install -d "$ROOT/usr/lib/tmpfiles.d"
		echo 'z /dev/zfs 0666 - -' > "$ROOT/usr/lib/tmpfiles.d/zfs-node-permission.conf"
	]])
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/COPYRIGHT")
	zlicense(src .. "/NOTICE")
	zlicense(src .. "/lib/libzfs/THIRDPARTYLICENSE.openssl")
end

function test()
	-- What works without the kernel modules: every implementation of the
	-- RAID-Z code against the plain one, the programs' version, and the
	-- files that start a system from ZFS.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/raidz_test"
		# It fails after printing its own version, as no module is loaded
		# (`zfs version` asks for the module first).
		{ "$ROOT/usr/bin/zfs" --version 2>/dev/null || :; } | grep -F "zfs-$VER"

		"$ROOT/usr/bin/zgenhostid" -o "$PWD/hostid.test" deadbeef
		test "$(od -An -tx1 "$PWD/hostid.test" | tr -d ' ')" = efbeadde
		rm "$PWD/hostid.test"

		for f in zfs zpool mount.zfs fsck.zfs zed zarcstat zarcsummary; do
			test -x "$ROOT/usr/bin/$f" || { echo "missing $f" >&2; exit 1; }
		done
		readelf -d "$ROOT"/usr/lib/libzfs.so.7 | grep -q libcrypto
		test -x "$ROOT/usr/lib/systemd/system-generators/zfs-mount-generator"
		test -f "$ROOT/usr/lib/systemd/system/zfs-import-scan.service"
		test -f "$ROOT/usr/lib/udev/rules.d/90-zfs.rules"
		test -x "$ROOT/usr/lib/dracut/modules.d/90zfs/module-setup.sh"
		# Its install(), with dracut's functions replaced: a generic initramfs
		# gets the host ID, not only one for this host (-H).
		d="$(mktemp -d)"
		mkdir "$d/etc"
		: > "$d/etc/hostid"
		(
			for f in inst_rules inst_multiple inst_libdir_file inst_hook inst_script; do
				eval "$f() { :; }"
			done
			inst_simple() { echo "$*" >> "$d/installed"; }
			dracut_module_included() { return 1; }
			hostonly= systemdutildir= moddir=/none dracutsysrootdir="$d" initdir="$d/initramfs"
			. "$ROOT/usr/lib/dracut/modules.d/90zfs/module-setup.sh"
			install
		)
		grep -x /etc/hostid "$d/installed"
		rm -r "$d"
		test -d "$ROOT/usr/share/zfs/compatibility.d"
		test -e "$ROOT/usr/share/bash-completion/completions/zpool"
		test ! -e "$ROOT/etc/init.d"
		test ! -e "$ROOT/usr/sbin"
	]],
		{ VER = version }
	)
	return true
end
