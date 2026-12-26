local version = ZOI.VERSION or "6.2.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's PKGBUILD and
-- Alpine Linux's APKBUILD (sha512). Upstream signs it with Andreas
-- Steffen's key (948F158A4E76A27BF3D07532DF42C170B34DBA77, the one Arch
-- Linux lists), whose bindings are SHA-1 only, which Zoi's signature
-- policy rejects, so it is pinned by hash.
local sha512 =
	"9715b011404ce1c66b1404a4a971748de78d291d0ae1e60ef06347d8d447612b641f9bab466a93e34009a0f3bed1ca42c564218f6b32522a1b3f07538572a6c1"

-- strongSwan, the IKEv1/IKEv2 IPsec daemon (charon, swanctl and the
-- legacy ipsec/stroke tools), as Arch Linux configures it: OpenSSL, the
-- EAP methods (AKA, SIM, GTC, MD5, MS-CHAPv2, PEAP, RADIUS, TLS, TTLS),
-- XAUTH (EAP, PAM, noauth), the SQL, SQLite, MySQL and LDAP plugins,
-- PKCS#11, curl fetching, DHCP and farp, HA, the agent, unity and
-- connmark plugins, ML-KEM, systemd (charon-systemd), libcap
-- capabilities, the integrity test, charon-cmd, and charon-nm for
-- NetworkManager's strongSwan plugin (@main/networkmanager-strongswan),
-- plus the vici Python package (a wheel) and Ruby gem. AES-NI is built
-- on x86_64 only. The MySQL, LDAP and NetworkManager plugins link
-- libraries that, as Arch Linux, are optional at run time (only the
-- plugins that are loaded need them). Upstream's unit tests run in test().

metadata({
	name = "strongswan",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Open source IPsec implementation",
	website = "https://www.strongswan.org/",
	git = "https://github.com/strongswan/strongswan",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The strongSwan Project",
		website = "https://www.strongswan.org/",
	},
	bins = {
		"charon-cmd",
		"charon-systemd",
		"ipsec",
		"pki",
		"swanctl",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "swanctl" },
		hints = { dnf = "strongswan", pacman = "strongswan", apt = "strongswan-swanctl" },
	},
	-- As Arch Linux (the plugin configuration files of
	-- /etc/strongswan.d/charon are kept too).
	backup = {
		"${usrroot}/etc/ipsec.conf",
		"${usrroot}/etc/ipsec.secrets",
		"${usrroot}/etc/swanctl/swanctl.conf",
		"${usrroot}/etc/strongswan.conf",
		"${usrroot}/etc/strongswan.d/charon-logging.conf",
		"${usrroot}/etc/strongswan.d/charon-nm.conf",
		"${usrroot}/etc/strongswan.d/charon-systemd.conf",
		"${usrroot}/etc/strongswan.d/charon.conf",
		"${usrroot}/etc/strongswan.d/pki.conf",
		"${usrroot}/etc/strongswan.d/pool.conf",
		"${usrroot}/etc/strongswan.d/starter.conf",
		"${usrroot}/etc/strongswan.d/swanctl.conf",
	},
	tags = { "c", "vpn", "ipsec", "ikev2", "network", "daemon" },
	sources = {
		{
			url = "https://download.strongswan.org/strongswan-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/bison",
					"zoi:@core/curl",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gmp",
					"zoi:@core/libcap",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/networkmanager:libs",
					"zoi:@core/openldap",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/ruby",
					"zoi:@core/sqlite",
					"zoi:@core/systemd",
					"zoi:@main/mariadb:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/iproute2",
			"zoi:@core/libcap",
			"zoi:@core/openssl",
			"zoi:@core/pam",
			"zoi:@core/sqlite",
			"zoi:@core/systemd:libs",
		},
		optional = {
			"zoi:@core/networkmanager:libs: NetworkManager support (charon-nm)",
			"zoi:@main/mariadb:libs: MySQL support",
			"zoi:@core/ruby: Ruby support (the vici gem)",
			"zoi:@core/python: Python support (the vici package)",
			"zoi:@main/openresolv: the resolve plugin",
			"zoi:@core/openldap:libs: LDAP support",
		},
	},
})

local src = "strongswan-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# As Arch Linux: build the vici wheel without network access.
			sed -i 's/$(PYTHON) -m build/$(PYTHON) -m build --wheel --no-isolation/' \
				src/libcharon/plugins/vici/python/Makefile.am
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options; AES-NI only where the CPU has it.
	local flags = {
		"--prefix=/usr",
		"--libexecdir=/usr/lib",
		"--sbindir=/usr/bin",
		"--sysconfdir=/etc",
		"--with-capabilities=libcap",
		"--with-ipsecdir=/usr/lib/strongswan",
		"--with-nm-ca-dir=/etc/ssl/certs",
		"--enable-agent",
		"--enable-attr-sql",
		"--enable-bypass-lan",
		"--enable-chapoly",
		"--enable-cmd",
		"--enable-connmark",
		"--enable-curl",
		"--enable-dhcp",
		"--enable-dnscert",
		"--enable-eap-aka",
		"--enable-eap-aka-3gpp2",
		"--enable-eap-dynamic",
		"--enable-eap-gtc",
		"--enable-eap-identity",
		"--enable-eap-md5",
		"--enable-eap-mschapv2",
		"--enable-eap-peap",
		"--enable-eap-radius",
		"--enable-eap-sim",
		"--enable-eap-simaka-pseudonym",
		"--enable-eap-simaka-reauth",
		"--enable-eap-sim-file",
		"--enable-eap-tls",
		"--enable-eap-ttls",
		"--enable-ext-auth",
		"--enable-farp",
		"--enable-forecast",
		"--enable-ha",
		"--enable-integrity-test",
		"--enable-ldap",
		"--enable-mgf1",
		"--enable-ml",
		"--enable-mysql",
		"--enable-nm",
		"--enable-openssl",
		"--enable-pkcs11",
		"--enable-python-wheels",
		"--enable-radattr",
		"--enable-ruby-gems",
		"--enable-ruby-gems-install",
		"--enable-sha3",
		"--enable-sql",
		"--enable-sqlite",
		"--enable-stroke",
		"--enable-swanctl",
		"--enable-systemd",
		"--enable-unity",
		"--enable-vici",
		"--enable-xauth-eap",
		"--enable-xauth-noauth",
		"--enable-xauth-pam",
	}
	if SYSTEM.ARCH == "amd64" then
		table.insert(flags, "--enable-aesni")
	end
	once.run("built", function()
		sh.run([[cd "$SRC" && ./configure ]] .. sh.words(flags) .. [[ && make -j"$(nproc)"]], { SRC = src })
	end)
end

function package()
	sh.run(
		[[
		gemdir="$(gem env gemdir)"
		make -C "$SRC" DESTDIR="$ROOT" install
		python -m installer --destdir="$ROOT" "$SRC"/src/libcharon/plugins/vici/python/dist/*.whl
		rm -r "$ROOT$gemdir/cache"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's unit tests, then the staged programs, plugins and vici
	-- bindings.
	sh.run(
		[[
		make -C "$SRC" -j"$(nproc)" check
		export LD_LIBRARY_PATH="$ROOT/usr/lib/ipsec"
		: > test.conf
		export STRONGSWAN_CONF="$PWD/test.conf"
		"$ROOT/usr/bin/swanctl" --help 2>&1 | grep "$VER"
		"$ROOT/usr/bin/pki" --help 2>&1 | grep 'strongSwan'
		test -x "$ROOT/usr/lib/strongswan/charon"
		test -x "$ROOT/usr/lib/strongswan/charon-nm"
		readelf -d "$ROOT/usr/lib/strongswan/charon-nm" | grep -q 'libnm\.so'
		for p in openssl eap-tls eap-mschapv2 xauth-pam sqlite mysql ldap vici pkcs11 curl; do
			test -f "$ROOT/usr/lib/ipsec/plugins/libstrongswan-$p.so"
		done
		test -f "$ROOT/usr/lib/systemd/system/strongswan.service"
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		PYTHONPATH="$site" python3 -c 'import vici'
		ls "$ROOT$(gem env gemdir)"/gems/vici-* >/dev/null
	]],
		{ SRC = src, VER = version }
	)
	return true
end
