local version = ZOI.VERSION or "0.9.3"
local sha512 = "c5947eb7af4944d766cf9cff196d05ffc567e5162ffde36a5adaa7d147097709071e003748d4bb6396282ff8c7436863b8fb7863aad973ac7a9cd86856f2c0e6"
-- Upstream publishes no signature, only a sha512 checksum file next to the
-- release tarball; the tarball is pinned by that hash, which matches Arch
-- Linux's PKGBUILD (sha512).

metadata({
	name = "gssproxy",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GSSAPI Proxy",
	website = "https://github.com/gssapi/gssproxy",
	git = "https://github.com/gssapi/gssproxy",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simo Sorce and the gssproxy contributors",
		website = "https://github.com/gssapi/gssproxy",
	},
	bins = { "gssproxy" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gssproxy" },
		hints = { dnf = "gssproxy", pacman = "gssproxy" },
	},
	backup = {
		"${usrroot}/etc/gssproxy/gssproxy.conf",
		"${usrroot}/etc/gssproxy/24-nfs-server.conf",
		"${usrroot}/etc/gssproxy/80-httpd.conf",
		"${usrroot}/etc/gssproxy/99-network-fs-clients.conf",
		"${usrroot}/etc/gss/mech.d/proxymech.conf",
	},
	tags = { "c", "daemon", "authentication", "kerberos" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/ding-libs",
					"zoi:@core/docbook-xsl",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/krb5",
					"zoi:@core/libverto",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/po4a",
					"zoi:@core/popt",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/ding-libs",
			"zoi:@core/glibc",
			"zoi:@core/krb5",
			-- Arch Linux's libverto-module-base: libverto with its
			-- libevent module.
			"zoi:@core/libverto",
			"zoi:@core/popt",
			"zoi:@core/systemd:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/gssapi/gssproxy/releases/download/v$VER/gssproxy-$VER.tar.gz" \
			-o "gssproxy-$VER.tar.gz"
		echo "$SHA512  gssproxy-$VER.tar.gz" | sha512sum -c -
		tar -xf "gssproxy-$VER.tar.gz"
		cd "gssproxy-$VER"
		autoreconf -vfi
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD. Arch's check() runs a
	-- `test_proxymech` make target that 0.9.3 no longer has, and the full
	-- test suite needs a KDC and socket/nss wrappers, so no tests run here.
	cmd(
		[[
		cd "gssproxy-$VER"
		./configure --prefix=/usr \
			--sysconfdir=/etc \
			--with-pubconf-path=/etc/gssproxy \
			--sbindir=/usr/bin \
			--localstatedir=/var \
			--without-selinux \
			--with-initscript=systemd \
			--with-gpp-default-behavior=REMOTE_FIRST
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "gssproxy-$VER"
		make DESTDIR="$ROOT" install

		# Empty directories
		rm -rf "$ROOT/usr/include"
		rm -rf "$ROOT/usr/share/doc"

		# Default configuration files
		install -m644 examples/gssproxy.conf "$ROOT/etc/gssproxy/gssproxy.conf"
		# NFS services
		install -m644 examples/24-nfs-server.conf "$ROOT/etc/gssproxy/24-nfs-server.conf"
		install -m644 examples/99-network-fs-clients.conf "$ROOT/etc/gssproxy/99-network-fs-clients.conf"
		# httpd service, run as the http user (uid 33, from filesystem)
		install -m644 examples/80-httpd.conf "$ROOT/etc/gssproxy/80-httpd.conf"
		sed -i -e "s:euid = apache:euid = http:" "$ROOT/etc/gssproxy/80-httpd.conf"

		# Replay cache (Arch Linux FS#51574)
		install -m700 -d "$ROOT/var/lib/gssproxy/rcache"
	]],
		opts
	)

	zlicense("gssproxy-" .. version .. "/COPYING")
end

function test()
	cmd([["$ROOT/usr/bin/gssproxy" --version]], opts)
	return true
end
