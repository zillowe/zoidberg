local version = ZOI.VERSION or "0.9.3.1"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The tag's archive; upstream publishes no release tarball or checksum for
-- this version, so the hash is of the archive as downloaded.
local sha256 = "ad8373f7cefe19892d507b17e6dd9f688f9aab271b1e655038f5210ffcc6acf8"

-- Joins a computer to an Active Directory domain and manages its accounts
-- there; realmd runs it. As Arch Linux's recipe (AUR), but with SELinux, as
-- Fedora: it labels the keytabs it writes, and its policy module, with the
-- labels for further keytabs, is in /usr/share/selinux/packages/targeted (not
-- loaded by itself).

metadata({
	name = "adcli",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Tool for joining an Active Directory domain and managing its accounts",
	website = "https://www.freedesktop.org/software/realmd/adcli/adcli.html",
	git = "https://gitlab.freedesktop.org/realmd/adcli",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stef Walter, Sumit Bose and the realmd developers",
		website = "https://gitlab.freedesktop.org/realmd/adcli",
	},
	bins = { "adcli" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "adcli" },
		hints = { dnf = "adcli", apt = "adcli" },
	},
	tags = { "c", "cli", "active-directory", "kerberos", "ldap" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/realmd/adcli/-/archive/"
				.. version
				.. "/adcli-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/cyrus-sasl",
					"zoi:@core/docbook/xml",
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/krb5",
					"zoi:@core/libselinux",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/openldap",
					"zoi:@core/pkgconf",
					-- The policy module is built with its Makefile.
					"zoi:@core/selinux-policy:devel",
					"zoi:@core/util-linux",
					"zoi:@core/xmlto",
					"zoi:@main/samba:smbclient",
				},
			},
		},
	},
	runtime = {
		required = {
			-- With its GSSAPI plugin, which signs in to the domain.
			"zoi:@core/cyrus-sasl",
			"zoi:@core/glibc",
			"zoi:@core/krb5",
			"zoi:@core/libselinux",
			"zoi:@core/openldap:libs",
			-- libnetapi (offline join) and net, for Samba's secrets.
			"zoi:@main/samba:smbclient",
		},
	},
})

local src = "adcli-" .. version

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--sysconfdir=/etc",
			"--enable-selinux-support",
			"--enable-offline-join-support",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	autotools.check(src)
	sh.run(
		[[
		"$ROOT/usr/bin/adcli" --version | grep -qF "$VER"
		ls "$ROOT"/usr/share/man/man8/adcli.8* >/dev/null
		readelf -d "$ROOT/usr/bin/adcli" | grep -F 'libselinux.so.1'
		test -s "$ROOT/usr/share/selinux/packages/targeted/adcli.pp"
	]],
		{ VER = version }
	)
	return true
end
