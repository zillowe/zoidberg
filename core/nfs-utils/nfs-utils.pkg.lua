local version = ZOI.VERSION or "3.2.1"
local once = REQUIRE("once")
local sha512 = "4dd3a777b5f07c67cc36838a67b34305e7fd43d823de8935498653360f74ef7c25ef86ade02d3bafe85fef988438bff4a48c3db0aa3bf941a527b43b55785985"
-- No distribution publishes a sha512 for 3.2.1 yet, so the hash was computed
-- from the downloaded tarball, whose sha256 matches Arch Linux's PKGBUILD
-- and whose signature (kernel.org signs the uncompressed tar) was checked
-- with GnuPG against Steve Dickson's key
-- (E1B71E339E20A10A676F7CB69AFB1D681A125177, signing subkey
-- FEFAD1BB14447F4968C1971095D24347967C393E), the one Arch Linux lists.
-- The signature is not verified at build time: that key has only SHA-1
-- self-signatures, which Zoi's signature policy (Sequoia's standard policy)
-- rejects, so the release is pinned by hash.

-- As Arch Linux's nfs-utils pkgbase: `main` is the NFS programs (Arch's
-- nfs-utils) and `nfsidmap` the ID mapping library (Arch's nfsidmap), built
-- from the same source.
metadata({
	name = "nfs-utils",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Support programs for Network File Systems",
	website = "https://linux-nfs.org/",
	git = "https://git.linux-nfs.org/?p=steved/nfs-utils.git",
	-- nfs-utils is GPL-2.0-or-later; libnfsidmap (the nfsidmap
	-- sub-package) is under the University of Michigan's BSD-3-Clause
	-- license.
	license = "GPL-2.0-or-later AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steve Dickson and the Linux NFS contributors",
		website = "https://linux-nfs.org/",
	},
	bins = {
		"exportfs",
		"fsidd",
		"mount.nfs",
		"mount.nfs4",
		"mountstats",
		"nfs-fh-verify",
		"nfsconf",
		"nfsd-iomode-advisor",
		"nfsdcld",
		"nfsdclddb",
		"nfsdclnts",
		"nfsdctl",
		"nfsidmap",
		"nfsiostat",
		"nfsrahead",
		"nfsref",
		"nfsstat",
		"nfsv4.exportd",
		"rpc.gssd",
		"rpc.idmapd",
		"rpc.mountd",
		"rpc.nfsd",
		"rpc.statd",
		"rpcctl",
		"rpcdebug",
		"showmount",
		"sm-notify",
		"start-statd",
		"umount.nfs",
		"umount.nfs4",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		nfsidmap = {},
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
			commands = { "fsidd" },
			hints = { dnf = "nfs-utils", pacman = "nfs-utils" },
		},
		nfsidmap = {
			libs = { "libnfsidmap.so.1" },
			hints = { dnf = "libnfsidmap" },
		},
	},
	sub_packages = { "main", "nfsidmap" },
	main_subs = { "main" },
	backup = {
		-- main
		"${usrroot}/etc/exports",
		"${usrroot}/etc/nfs.conf",
		"${usrroot}/etc/nfsmount.conf",
		"${usrroot}/var/lib/nfs/etab",
		"${usrroot}/var/lib/nfs/rmtab",
		-- nfsidmap
		"${usrroot}/etc/idmapd.conf",
	},
	tags = { "c", "daemon", "cli", "nfs", "filesystem" },
	sources = {
		{
			url = {
				"https://cdn.kernel.org/pub/linux/utils/nfs-utils/" .. version .. "/nfs-utils-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/linux/utils/nfs-utils/" .. version .. "/nfs-utils-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/utils/nfs-utils/" .. version .. "/nfs-utils-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc",
					"zoi:@core/keyutils",
					"zoi:@core/krb5",
					"zoi:@core/libcap",
					"zoi:@core/libevent",
					"zoi:@core/libnl",
					"zoi:@core/libtirpc",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/openldap",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
					"zoi:@core/rpcsvc-proto",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@core/util-linux",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					-- chown, for the hook.
					"zoi:@core/coreutils",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/gssproxy",
					"zoi:@core/keyutils",
					"zoi:@core/krb5",
					"zoi:@core/libcap",
					"zoi:@core/libevent",
					"zoi:@core/libnl",
					"zoi:@core/libtirpc",
					"zoi:@core/libxml2",
					"zoi:@core/nfs-utils:nfsidmap",
					"zoi:@core/readline",
					"zoi:@core/rpcbind",
					-- Arch Linux lists sqlite as optional, but nfsdcld (which
					-- nfs-server.service wants) and fsidd link libsqlite3 and
					-- cannot start without it.
					"zoi:@core/sqlite",
					"zoi:@core/util-linux:libs",
				},
				optional = {
					"zoi:@core/python: for rpcctl, nfsiostat, nfsdclnts and mountstats usage",
				},
			},
			nfsidmap = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/krb5",
					"zoi:@core/openldap:libs",
				},
			},
		},
	},
})

-- The server; mounting NFS shares needs no service enabled.
service({
	units = {
		systemd = { "nfs-server.service" },
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- Once, for both sub-packages' runs.
	once.run("prepared", function()
		cmd(
			[[
			cd "nfs-utils-$VER"

			# As Arch Linux: programs in /usr/bin instead of /sbin and libexec
			sed -i "s|sbindir = /sbin|sbindir = /usr/bin|g" utils/*/Makefile.am
			sed -i "s|sbin|bin|" utils/nfsidmap/id_resolver.conf
			sed -i "s|libexec|bin|" tools/nfsrahead/99-nfs.rules
			autoreconf -vfi
		]],
			opts
		)
	end)
end

function build()
	-- Options follow Arch Linux's PKGBUILD. Built once, for both
	-- sub-packages' runs.
	once.run("built", function()
		cmd(
			[[
			cd "nfs-utils-$VER"
			./configure --prefix=/usr \
				--sbindir=/usr/bin \
				--sysconfdir=/etc \
				--libexecdir=/usr/bin \
				--with-statedir=/var/lib/nfs \
				--with-statdpath=/var/lib/nfs/statd \
				--with-start-statd=/usr/bin/start-statd \
				--enable-nfsv4server \
				--enable-gss \
				--without-tcp-wrappers \
				--enable-ipv6 \
				--enable-libmount-mount \
				--enable-mountconfig \
				--with-systemd
			sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
			make
		]],
			opts
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local src = "nfs-utils-" .. version

	if sub == "main" or sub == "" then
		cmd(
			[[
			cd "nfs-utils-$VER"
			make DESTDIR="$ROOT" install

			install -D -m 644 utils/mount/nfsmount.conf "$ROOT/etc/nfsmount.conf"
			install -D -m 644 nfs.conf "$ROOT/etc/nfs.conf"

			install -d -m 755 "$ROOT/usr/share/doc/nfs-utils"
			install -D -m 644 systemd/README "$ROOT/usr/share/doc/nfs-utils/README.systemd"
			install -m 644 NEWS README "$ROOT/usr/share/doc/nfs-utils/"

			# Empty exports file
			install -D -m 644 "$PKGLUADIR/files/exports" "$ROOT/etc/exports"

			# Configuration for the idmapper of newer kernels
			install -D -m 644 utils/nfsidmap/id_resolver.conf "$ROOT/etc/request-key.d/id_resolver.conf"

			mkdir "$ROOT/etc/exports.d"
			mkdir -m 555 "$ROOT/var/lib/nfs/rpc_pipefs"
			mkdir "$ROOT/var/lib/nfs/v4recovery"

			# The rpcuser user (uid 34, Arch FS#75536). Arch Linux makes
			# statd's directory owned by 34:34 at build time; here the
			# post_install hook does, as the build does not run as root.
			install -D -m 644 "$PKGLUADIR/files/nfs-utils.sysusers" "$ROOT/usr/lib/sysusers.d/rpcuser.conf"
			chmod -R 700 "$ROOT/var/lib/nfs/statd"
			chmod 644 "$ROOT/var/lib/nfs/statd/state"

			# libnfsidmap belongs to the nfsidmap sub-package
			rm -rf "$ROOT/usr/include"
			rm -rf "$ROOT"/usr/lib/libnfsidmap*
			rm -rf "$ROOT/usr/lib/pkgconfig"
			rm "$ROOT"/usr/share/man/man3/nfs4_uid_to_name* "$ROOT"/usr/share/man/man5/idmapd.conf*
			rm -rf "$ROOT/usr/share/man/man3"
		]],
			opts
		)
		zlicense(src .. "/COPYING")
	elseif sub == "nfsidmap" then
		cmd(
			[[
			cd "nfs-utils-$VER"
			make -C support DESTDIR="$ROOT" install

			# Part of the main sub-package
			rm "$ROOT/usr/bin/fsidd"
			rmdir "$ROOT/usr/bin"

			install -D -m 644 support/nfsidmap/idmapd.conf "$ROOT/etc/idmapd.conf"
		]],
			opts
		)
		zlicense(src .. "/support/nfsidmap/COPYING")
	end
end

-- Arch Linux's package gives statd's state directory to rpcuser (uid and
-- gid 34, fixed by the sysusers entry). Hooks run for every sub-package
-- installed, so this only acts when the main sub-package's directory exists.
hooks({
	post_install = {
		[[
		if [ -d /var/lib/nfs/statd ]; then
			chown -R 34:34 /var/lib/nfs/statd
		fi
		]],
	},
	post_upgrade = {
		[[
		if [ -d /var/lib/nfs/statd ]; then
			chown -R 34:34 /var/lib/nfs/statd
		fi
		]],
	},
})

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "nfsidmap" then
		cmd(
			[[
			test -L "$ROOT/usr/lib/libnfsidmap.so"
			test -f "$ROOT/usr/lib/libnfsidmap/nsswitch.so"
			test -f "$ROOT/usr/include/nfsidmap.h"
			test -f "$ROOT/usr/lib/pkgconfig/libnfsidmap.pc"
		]],
			opts
		)
	else
		-- Upstream's checks, as Arch Linux's check() runs them (moved here
		-- from build()); then the staged nfsconf sets and reads back a value
		-- in a copy of the shipped nfs.conf. The daemons need root and the
		-- kernel's NFS support.
		cmd(
			[[
			make -C "nfs-utils-$VER" check
			"$ROOT/usr/bin/nfsstat" --version
			# 3.2.1 still calls itself 3.1.1 (upstream's configure.ac).
			own="$(sed -n "s/^PACKAGE_VERSION='\(.*\)'/\1/p" "nfs-utils-$VER/configure")"
			"$ROOT/usr/bin/mount.nfs" -V | grep -F "nfs-utils $own"
			test -f "$ROOT/usr/lib/systemd/system/nfs-server.service"
			test -f "$ROOT/usr/lib/sysusers.d/rpcuser.conf"
			c="$(mktemp "$PWD/nfs-conf.XXXXXX")"
			cp "$ROOT/etc/nfs.conf" "$c"
			"$ROOT/usr/bin/nfsconf" --file "$c" --set nfsd threads 16
			test "$("$ROOT/usr/bin/nfsconf" --file "$c" --get nfsd threads)" = 16
			"$ROOT/usr/bin/nfsconf" --file "$c" --isset nfsd threads
			rm -f "$c"
		]],
			opts
		)
	end
	return true
end
