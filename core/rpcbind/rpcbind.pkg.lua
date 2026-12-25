local version = ZOI.VERSION or "1.3.1"
local sha512 = "364e841749cd00cf526b2d4a145be9c11fa9531637c8450cbb06f26502434ee890ccd5926ad3adad7b13fa9552a3a821801d24470b95108b9cafcfa023f562c8"
-- Upstream publishes no signature for its SourceForge release tarballs; the
-- tarball is pinned by hash. No distribution publishes a sha512 of it (the
-- file Fedora lists under the same name differs): it was computed from the
-- tarball, whose sha256 matches Arch Linux's PKGBUILD.

metadata({
	name = "rpcbind",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "portmap replacement which supports RPC over various protocols",
	website = "https://rpcbind.sourceforge.net/",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sun Microsystems and the rpcbind contributors",
		website = "https://rpcbind.sourceforge.net/",
	},
	bins = {
		"rpcbind",
		"rpcinfo",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "rpcbind" },
		hints = { dnf = "rpcbind", pacman = "rpcbind" },
	},
	backup = {
		"${usrroot}/etc/conf.d/rpcbind",
	},
	tags = { "c", "daemon", "rpc", "networking" },
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/sourceforge/rpcbind/rpcbind-" .. version .. ".tar.bz2",
				"https://sources.buildroot.net/rpcbind/rpcbind-" .. version .. ".tar.bz2",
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
					"zoi:@core/gcc",
					"zoi:@core/libtirpc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libtirpc",
			"zoi:@core/systemd:libs",
		},
	},
})

service({
	units = {
		systemd = { "rpcbind.socket", "rpcbind.service" },
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "rpcbind-$VER"

		# Arch Linux's patches: use the IANA service name (sunrpc) for port
		# 111 in rpcbind and rpcinfo (Arch FS#20273), and read the
		# distribution's configuration file in the unit (Arch FS#52058).
		patch -Np1 -i "$PKGLUADIR/patches/rpcbind-sunrpc.patch"
		patch -Np1 -i "$PKGLUADIR/patches/rpcinfo-sunrpc.patch"
		patch -Np1 -i "$PKGLUADIR/patches/systemd_service.diff"

		# Fix version number reporting
		sed -i "s:AC_INIT(rpcbind, 1.2.9):AC_INIT(rpcbind, $VER):" configure.ac
		autoreconf -vfi
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "rpcbind-$VER"
		./configure --prefix=/usr --sbindir=/usr/bin \
			--with-rpcuser=rpc \
			--enable-warmstarts \
			--with-statedir=/var/lib/rpcbind \
			--enable-rmtcalls
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "rpcbind-$VER"
		make DESTDIR="$ROOT" install

		files="$PKGLUADIR/files"
		install -Dm644 "$files/rpcbind.conf" "$ROOT/etc/conf.d/rpcbind"
		# Man page upstream does not install (Arch FS#21271)
		install -m644 man/rpcinfo.8 "$ROOT/usr/share/man/man8/"
		# The rpc user (uid 32) and its state directory
		install -Dm644 "$files/rpcbind.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/rpcbind.conf"
		install -Dm644 "$files/rpcbind.sysusers" "$ROOT/usr/lib/sysusers.d/rpcbind.conf"
	]],
		opts
	)

	zlicense("rpcbind-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -x "$ROOT/usr/bin/rpcbind"
		test -x "$ROOT/usr/bin/rpcinfo"
		test -f "$ROOT/usr/lib/systemd/system/rpcbind.service"
		grep -q '^EnvironmentFile=/etc/conf.d/rpcbind' "$ROOT/usr/lib/systemd/system/rpcbind.service"
		test -f "$ROOT/usr/lib/sysusers.d/rpcbind.conf"
	]],
		opts
	)
	return true
end
