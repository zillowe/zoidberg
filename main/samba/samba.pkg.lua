local version = ZOI.VERSION or "4.25.3"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The samba.org release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512), published for 4.25.3 (Arch Linux has 4.25.4 with a BLAKE2 sum
-- only). samba.org signs the uncompressed tar (.tar.asc), which Zoi cannot
-- verify against the compressed download.
local sha512 =
	"c4b7a2b7ee5795ca07fd0644643dcc71fc856aa5f07550212a5fd9354fc91c8fcb49efed6b4ff8f7a3be12da5838a07e237771f1bc42a84fffa7efdece8076a8"

-- Samba, built and split as Arch Linux's samba packages, so that desktops
-- get the SMB client side (gvfs-smb, GNOME Settings' file sharing, KDE's
-- kio-extras and Dolphin's share plug-in) without the file server:
--   main:        smbd, nmbd, winbindd, the Python modules, samba-tool and
--                the server's units, PAM, logrotate and tmpfiles files
--   smbclient:   smbclient, rpcclient, net, nmblookup, smbget and the other
--                client tools, libsmbclient, libnetapi and the shared Samba
--                libraries, and the smb CUPS backend (Arch's smbclient)
--   libwbclient: the winbind client library (Arch's libwbclient)
--   ldb:         the LDAP-like database library, its tools, back ends and
--                modules (Arch's ldb), with the private libraries they
--                link. Arch leaves those in smbclient, and in ldb the two
--                modules that link Samba itself (ildap, ldbsamba_extensions):
--                each package then needs the other, which Zoi before 1.40
--                refuses to install.
-- Built as Arch Linux builds it (FHS layout, ADS, LDAP, winbind, ACLs,
-- systemd units, PAM with pam_winbind, the idmap, pdb and auth modules Arch
-- lists, io_uring, profiling data, the system talloc, tdb, tevent and popt,
-- ldb public), with Arch's logrotate, PAM and tmpfiles files (files/).
-- Differences from Arch Linux:
-- - No Active Directory domain controller (--without-ad-dc): it needs
--   python-dnspython and python-markdown in Samba's build, and Heimdal
--   bundled; it is a server role, not desktop plumbing. Kerberos comes from
--   the system's MIT krb5 instead (--with-system-mitkrb5, as Fedora), so
--   no bundled Heimdal is built; the AD DC modules (auth_samba4,
--   pdb_samba4) are left out with it.
-- - No GlusterFS VFS module (no glusterfs in Zoidberg) and no CephFS.
-- libbsd (core/libbsd) is linked and smbclient depends on cifs-utils
-- (@main/cifs-utils, mount.cifs), as Arch Linux.

-- First build: while true, smbclient goes without its runtime dependency
-- on @main/cifs-utils (nothing changes in the build). cifs-utils builds
-- against libwbclient, and installing it for that build would need
-- cifs-utils first: the first build is published without the runtime
-- dependency, the second pass restores it.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

-- Parse::Yapp, which samba's configure wants for its IDL compiler (not
-- packaged); only used during the build. The hash matches Fedora's sources
-- file (sha512).
local yapp_version = "1.21"
local yapp_sha512 =
	"dbf6182d4813ff7e355ea1713c748bfdf8290040a93f123acec645c7a1733fe457ab6e0ab51c4ec83cf82bc43d7fb35cbf89875df7b5c2ffc9635e85458cfeee"

metadata({
	name = "samba",
	repo = "main",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "SMB/CIFS file, print and login server and client for Unix",
	website = "https://www.samba.org/",
	git = "https://git.samba.org/samba.git",
	license = "GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Samba Team",
		website = "https://www.samba.org/",
	},
	sub_packages = { "main", "smbclient", "libwbclient", "ldb" },
	main_subs = { "main" },
	sub_bins = {
		main = { "smbd", "nmbd", "winbindd", "smbpasswd", "pdbedit", "testparm", "smbstatus", "wbinfo" },
		smbclient = {
			"smbclient",
			"rpcclient",
			"smbspool",
			"smbtree",
			"smbcacls",
			"smbcquotas",
			"smbget",
			"net",
			"nmblookup",
			"smbtar",
		},
		libwbclient = {},
		ldb = { "ldbadd", "ldbdel", "ldbedit", "ldbmodify", "ldbrename", "ldbsearch" },
	},
	sub_provides = {
		main = {},
		smbclient = { "libsmbclient.so", "libnetapi.so" },
		libwbclient = { "libwbclient.so" },
		ldb = { "libldb.so" },
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/logrotate.d/samba",
			"${usrroot}/etc/pam.d/samba",
			"${usrroot}/etc/conf.d/samba",
		},
		smbclient = {},
		libwbclient = {},
		ldb = {},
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
			commands = { "smbd" },
			hints = { dnf = "samba", pacman = "samba", apt = "samba" },
		},
		smbclient = {
			libs = { "libsmbclient.so.0" },
			commands = { "smbclient" },
			hints = { dnf = "samba-client", pacman = "smbclient", apt = "smbclient" },
		},
		libwbclient = {
			libs = { "libwbclient.so.0" },
			hints = { dnf = "libwbclient", pacman = "libwbclient", apt = "libwbclient0" },
		},
		ldb = {
			libs = { "libldb.so.2" },
			hints = { dnf = "libldb", pacman = "ldb", apt = "libldb2" },
		},
	},
	tags = { "c", "daemon", "smb", "cifs", "network", "filesharing", "library" },
	sources = {
		{
			url = {
				"https://download.samba.org/pub/samba/stable/samba-" .. version .. ".tar.gz",
				"https://www.samba.org/ftp/samba/stable/samba-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
		{
			url = "https://cpan.metacpan.org/authors/id/W/WB/WBRASWELL/Parse-Yapp-" .. yapp_version .. ".tar.gz",
			sha512 = yapp_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl:dev",
					"zoi:@core/bison",
					"zoi:@core/dbus",
					"zoi:@core/docbook/xsl",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/gpgme",
					"zoi:@core/icu",
					"zoi:@core/jansson",
					"zoi:@core/krb5",
					"zoi:@core/libarchive",
					"zoi:@core/libcap",
					"zoi:@core/libnsl",
					"zoi:@core/libtirpc",
					"zoi:@core/liburing",
					"zoi:@core/libxslt",
					"zoi:@core/libbsd:dev",
					"zoi:@core/lmdb",
					"zoi:@core/make",
					"zoi:@core/openldap",
					"zoi:@core/openldap:libs",
					"zoi:@core/pam",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/popt",
					"zoi:@core/python",
					"zoi:@core/readline",
					"zoi:@core/rpcsvc-proto",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@core/zlib",
					"zoi:@main/cups:dev",
					"zoi:@main/talloc:dev",
					"zoi:@main/tdb:dev",
					"zoi:@main/tevent:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/acl",
					"zoi:@core/dbus",
					"zoi:@core/gnutls",
					"zoi:@core/gpgme",
					"zoi:@core/jansson",
					"zoi:@core/krb5",
					"zoi:@core/libbsd",
					"zoi:@core/libcap",
					"zoi:@core/liburing",
					"zoi:@core/pam",
					"zoi:@core/popt",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
					"zoi:@main/cups:libs",
					"zoi:@main/samba:ldb",
					"zoi:@main/samba:libwbclient",
					"zoi:@main/samba:smbclient",
					"zoi:@main/talloc",
					"zoi:@main/tdb",
					"zoi:@main/tevent",
				},
				optional = {
					"zoi:@main/wsdd:to show the shares in Windows' network view",
				},
			},
			smbclient = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/icu",
					"zoi:@core/jansson",
					"zoi:@core/krb5",
					"zoi:@core/libarchive",
					"zoi:@core/libbsd",
					"zoi:@core/libnsl",
					"zoi:@core/libtirpc",
					"zoi:@core/openldap:libs",
					"zoi:@core/popt",
					"zoi:@core/readline",
					"zoi:@core/systemd:libs",
					"zoi:@core/zlib",
					"zoi:@main/cups:libs",
					"zoi:@main/samba:ldb",
					"zoi:@main/samba:libwbclient",
					"zoi:@main/talloc",
					"zoi:@main/tdb",
					"zoi:@main/tevent",
					-- see the first build at the top
					full_build_only("zoi:@main/cifs-utils"),
				},
			},
			libwbclient = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libbsd",
				},
			},
			ldb = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libbsd",
					"zoi:@core/lmdb",
					"zoi:@core/popt",
					"zoi:@main/talloc",
					"zoi:@main/tdb",
					"zoi:@main/tevent",
				},
				optional = {
					"zoi:@core/python:for the Python bindings",
				},
			},
		},
	},
})

-- The file server and its NetBIOS names. winbind.service and samba.service
-- (a domain controller) are for domains.
service({
	units = {
		systemd = { "smb.service", "nmb.service" },
	},
})

local src = "samba-" .. version

-- The files of each sub-package but main, which gets the rest (Arch
-- Linux's lists). smbclient takes the shared libraries left after
-- libwbclient and ldb took theirs.
local wbclient_files = {
	"usr/lib/libwbclient.so*",
	"usr/lib/pkgconfig/wbclient.pc",
	"usr/include/samba-4.0/wbclient.h",
}
local ldb_files = {
	"usr/bin/ldbadd",
	"usr/bin/ldbdel",
	"usr/bin/ldbedit",
	"usr/bin/ldbmodify",
	"usr/bin/ldbrename",
	"usr/bin/ldbsearch",
	"usr/lib/libldb*",
	"usr/lib/samba/ldb/asq.so",
	"usr/lib/samba/ldb/ldap.so",
	"usr/lib/samba/ldb/ldb.so",
	"usr/lib/samba/ldb/mdb.so",
	"usr/lib/samba/ldb/paged_searches.so",
	"usr/lib/samba/ldb/rdn_name.so",
	"usr/lib/samba/ldb/sample.so",
	"usr/lib/samba/ldb/server_sort.so",
	"usr/lib/samba/ldb/skel.so",
	"usr/lib/samba/ldb/tdb.so",
	"usr/lib/samba/libldb-*-private-samba.so",
	"usr/lib/samba/libpyldb-util.*-private-samba.so",
	"usr/lib/pkgconfig/ldb.pc",
	"usr/include/samba-4.0/ldb.h",
	"usr/include/samba-4.0/ldb_errors.h",
	"usr/include/samba-4.0/ldb_handlers.h",
	"usr/include/samba-4.0/ldb_module.h",
	"usr/include/samba-4.0/ldb_version.h",
	"usr/lib/python3*/site-packages/_ldb_text.py",
	"usr/lib/python3*/site-packages/ldb.cpython-*.so",
	"usr/share/man/man1/ldb*.1*",
	"usr/share/man/man3",
}
local smbclient_files = {
	"usr/bin/smbclient",
	"usr/bin/rpcclient",
	"usr/bin/smbspool",
	"usr/bin/smbtree",
	"usr/bin/smbcacls",
	"usr/bin/smbcquotas",
	"usr/bin/smbget",
	"usr/bin/net",
	"usr/bin/nmblookup",
	"usr/bin/smbtar",
	"usr/lib/lib*.so*",
	"usr/lib/samba/lib*.so*",
	-- the modules that link Samba's libraries
	"usr/lib/samba/ldb",
	"usr/lib/pkgconfig/smbclient.pc",
	"usr/lib/pkgconfig/netapi.pc",
	"usr/share/man/man1/smbclient.1*",
	"usr/share/man/man1/rpcclient.1*",
	"usr/share/man/man1/smbtree.1*",
	"usr/share/man/man1/smbcacls.1*",
	"usr/share/man/man1/smbcquotas.1*",
	"usr/share/man/man1/smbget.1*",
	"usr/share/man/man1/nmblookup.1*",
	"usr/share/man/man1/smbtar.1*",
	"usr/share/man/man8/smbspool.8*",
	"usr/share/man/man8/net.8*",
	"usr/share/man/man7/libsmbclient.7*",
	"usr/include/samba-4.0/libsmbclient.h",
	"usr/include/samba-4.0/netapi.h",
	"usr/lib/cups/backend/smb",
}

function build()
	once.run("built", function()
		sh.run(
			[[
			# Not named YAPP: configure takes the program from there.
			install -m755 "$YAPP_SRC/yapp" -Dt yapp-bin
			export PATH="$PWD/yapp-bin:$PATH" PERL5LIB="$PWD/$YAPP_SRC/lib"
			cd "$SRC"
			./configure --enable-fhs \
				--prefix=/usr \
				--sysconfdir=/etc \
				--sbindir=/usr/bin \
				--libdir=/usr/lib \
				--libexecdir=/usr/lib/samba \
				--localstatedir=/var \
				--with-configdir=/etc/samba \
				--with-lockdir=/var/cache/samba \
				--with-sockets-dir=/run/samba \
				--with-piddir=/run \
				--with-ads \
				--with-ldap \
				--with-winbind \
				--with-acl-support \
				--with-systemd \
				--systemd-install-services \
				--with-pam \
				--with-pammodulesdir=/usr/lib/security \
				--without-ad-dc \
				--with-system-mitkrb5 \
				--disable-glusterfs \
				--disable-cephfs \
				--private-libraries='!ldb' \
				--bundled-libraries='!tdb,!talloc,!pytalloc-util,!tevent,!popt,!pyldb-util' \
				--with-shared-modules=idmap_ad,idmap_rid,idmap_adex,idmap_hash,idmap_tdb2,pdb_tdbsam,pdb_ldap,pdb_ads,pdb_smbpasswd,pdb_wbc_sam,auth_unix,auth_wbc,auth_server,auth_netlogond,auth_script,vfs_io_uring \
				--disable-rpath-install \
				--with-profiling-data
			make -j"$(nproc)"
		]],
			{ SRC = src, YAPP_SRC = "Parse-Yapp-" .. yapp_version }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		cd "$SRC"
		make DESTDIR="$ROOT" install
		if [ ! -e "$ROOT/usr/bin/smbtar" ]; then
			install -m755 source3/script/smbtar "$ROOT/usr/bin/"
		fi
		# As Arch Linux: the CUPS backend, the server's environment file in
		# /etc/conf.d, Arch's tmpfiles, logrotate and PAM files, the private
		# directory and the spool directory.
		mkdir -p "$ROOT/usr/lib/cups/backend"
		ln -sf /usr/bin/smbspool "$ROOT/usr/lib/cups/backend/smb"
		sed -i -e '/^EnvironmentFile/ s/sysconfig/conf.d/' "$ROOT"/usr/lib/systemd/system/*.service
		install -Dm644 packaging/systemd/samba.sysconfig "$ROOT/etc/conf.d/samba"
		install -Dm644 "$PKGLUADIR/files/samba.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/samba.conf"
		install -Dm644 "$PKGLUADIR/files/samba.logrotate" "$ROOT/etc/logrotate.d/samba"
		install -Dm644 "$PKGLUADIR/files/samba.pam" "$ROOT/etc/pam.d/samba"
		install -dm700 "$ROOT/etc/samba/private"
		install -dm1777 "$ROOT/var/spool/samba"
		install -Dm644 examples/LDAP/samba.schema "$ROOT/usr/share/doc/samba/examples/LDAP/samba.schema"
		rm -rf "$ROOT/run" "$ROOT/var/run" "$ROOT/etc/sysconfig"
	]],
		{ SRC = src }
	)
	if sub == "libwbclient" then
		files.keep(wbclient_files)
	elseif sub == "ldb" then
		files.keep(ldb_files)
	elseif sub == "smbclient" then
		files.remove(wbclient_files)
		files.remove(ldb_files)
		files.keep(smbclient_files)
	else
		files.remove(wbclient_files)
		files.remove(ldb_files)
		files.remove(smbclient_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$SRC/bin/shared:$SRC/bin/shared/private"
			"$ROOT/usr/bin/smbd" --version | grep -F "$VER"
			printf '[global]\n\tworkgroup = ZOI\n[share]\n\tpath = /tmp\n' > smb-test.conf
			"$ROOT/usr/bin/testparm" -s smb-test.conf 2>/dev/null | grep -q 'workgroup = ZOI'
			test -f "$ROOT/usr/lib/systemd/system/smb.service"
			grep -q 'EnvironmentFile=-/etc/conf.d/samba' "$ROOT/usr/lib/systemd/system/smb.service"
			test -e "$ROOT/usr/lib/security/pam_winbind.so"
			test ! -e "$ROOT/usr/bin/samba"
		]],
		smbclient = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib:$ROOT/usr/lib/samba:$SRC/bin/shared:$SRC/bin/shared/private"
			"$ROOT/usr/bin/smbclient" --version | grep -F "$VER"
			test -e "$ROOT/usr/lib/libsmbclient.so.0"
			test -L "$ROOT/usr/lib/cups/backend/smb"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" smbclient
			test -f "$ROOT/usr/lib/samba/ldb/ildap.so"
			test -f "$ROOT/usr/lib/samba/ldb/ldbsamba_extensions.so"
			# Samba's replacement library links libbsd.
			find "$ROOT/usr/lib" -name '*.so*' -type f -exec readelf -d {} + 2>/dev/null | grep -q 'libbsd'
		]],
		libwbclient = [[
			test -e "$ROOT/usr/lib/libwbclient.so.0"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" wbclient
		]],
		ldb = [[
			test -e "$ROOT/usr/lib/libldb.so.2"
			test -x "$ROOT/usr/bin/ldbsearch"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" ldb
			# Complete without smbclient: a database with only its own files.
			export LD_LIBRARY_PATH="$ROOT/usr/lib:$ROOT/usr/lib/samba" LDB_MODULES_PATH="$ROOT/usr/lib/samba/ldb"
			for f in "$ROOT"/usr/bin/ldb* "$ROOT"/usr/lib/samba/ldb/*.so "$ROOT"/usr/lib/samba/*.so "$ROOT"/usr/lib/python3*/site-packages/*.so; do
				libs="$(ldd "$f")"
				if echo "$libs" | grep 'not found'; then echo "$f"; exit 1; fi
			done
			printf 'dn: cn=zoi\ncn: zoi\n' > ldb-test.ldif
			"$ROOT/usr/bin/ldbadd" -H "tdb://$PWD/ldb-test.tdb" ldb-test.ldif
			"$ROOT/usr/bin/ldbsearch" -H "tdb://$PWD/ldb-test.tdb" cn=zoi | grep -q '^cn: zoi$'
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
