local version = ZOI.VERSION or "0.9.3"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"c5947eb7af4944d766cf9cff196d05ffc567e5162ffde36a5adaa7d147097709071e003748d4bb6396282ff8c7436863b8fb7863aad973ac7a9cd86856f2c0e6"
-- Upstream publishes no signature, only a sha512 checksum file next to the
-- release tarball; the tarball is pinned by that hash, which matches Arch
-- Linux's PKGBUILD (sha512).

-- As Arch Linux builds it (0.9.3-2), with its patch of upstream fixes and
-- its check (test_proxymech). Upstream's full test suite needs a KDC and
-- socket/nss wrappers, which Arch does not run either.

metadata({
	name = "gssproxy",
	repo = "core",
	version = version,
	revision = "3",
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
	sources = {
		{
			url = "https://github.com/gssapi/gssproxy/releases/download/v" .. version .. "/gssproxy-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autoreconf
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/ding-libs",
					"zoi:@core/docbook/xsl",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/krb5",
					"zoi:@core/libselinux",
					"zoi:@core/libtool",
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
			"zoi:@core/libselinux",
			-- Arch Linux's libverto-module-base: libverto with its
			-- libevent module.
			"zoi:@core/libverto",
			"zoi:@core/popt",
			"zoi:@core/systemd:libs",
		},
	},
})

local src = "gssproxy-" .. version

function prepare()
	-- Arch Linux's git_fixes.patch, upstream fixes since 0.9.3 that make
	-- NFSv4 with Kerberos work again: workers stop before shared state is
	-- freed, a NULL name is rejected, and the systemd unit allows the
	-- network and ptrace access the kernel's upcalls need.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/0001-upstream-fixes-for-nfsv4-kerberos.patch"
			autoreconf -vfi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options.
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--with-pubconf-path=/etc/gssproxy",
		"--sbindir=/usr/bin",
		"--localstatedir=/var",
		"--with-selinux",
		"--with-initscript=systemd",
		"--with-gpp-default-behavior=REMOTE_FIRST",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run(
		[[
		cd "$SRC"
		# Empty directories.
		rm -rf "$ROOT/usr/include" "$ROOT/usr/share/doc"
		find "$ROOT/usr/lib" -name '*.la' -delete

		# Default configuration files, as Arch Linux.
		install -m644 examples/gssproxy.conf "$ROOT/etc/gssproxy/gssproxy.conf"
		# NFS services.
		install -m644 examples/24-nfs-server.conf "$ROOT/etc/gssproxy/24-nfs-server.conf"
		install -m644 examples/99-network-fs-clients.conf "$ROOT/etc/gssproxy/99-network-fs-clients.conf"
		# httpd service, run as the http user (uid 33, from filesystem).
		install -m644 examples/80-httpd.conf "$ROOT/etc/gssproxy/80-httpd.conf"
		sed -i -e "s:euid = apache:euid = http:" "$ROOT/etc/gssproxy/80-httpd.conf"

		# Replay cache (Arch Linux FS#51574).
		install -m700 -d "$ROOT/var/lib/gssproxy/rcache"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Arch Linux's check: the GSSAPI mechanism module loads (dlopen with
	-- all its symbols resolved). Then the staged daemon, its configuration
	-- files, the mechanism's registration and the patched systemd unit.
	sh.run([[make -C "$SRC" test_proxymech]], { SRC = src })
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/gssproxy" --version
		test -f "$ROOT/usr/lib/gssproxy/proxymech.so"
		grep -q 'proxymech.so' "$ROOT/etc/gss/mech.d/proxymech.conf"
		grep -q 'euid = http' "$ROOT/etc/gssproxy/80-httpd.conf"
		grep -q '^\[gssproxy\]' "$ROOT/etc/gssproxy/gssproxy.conf"
		u="$ROOT/usr/lib/systemd/system/gssproxy.service"
		grep -q 'CAP_SYS_PTRACE' "$u"
		if grep -q '^PrivateNetwork=yes' "$u"; then exit 1; fi
		test -d "$ROOT/var/lib/gssproxy/rcache"
	]])
	return true
end
