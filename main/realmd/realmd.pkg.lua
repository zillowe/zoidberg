local version = ZOI.VERSION or "0.17.1"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The tag's archive; the hash matches Arch Linux's recipe (AUR).
local sha256 = "e8b51d5918418e9dc55006f0371831ab841f00a065baf2d001b6b5245f24a532"

-- Finds and joins Active Directory domains: the realmd D-Bus service and the
-- realm tool, which GNOME Settings, Cockpit and administrators use. It sets
-- up SSSD for the domain's accounts and adcli for the join.
--
-- Built with upstream's neutral defaults; files/realmd-distro.conf has Parlex
-- Linux's paths and commands. Fedora turns the logins on with authselect;
-- here files/parlex-logins adds SSSD to /etc/nsswitch.conf and
-- /etc/pam.d/system-auth when a domain is joined, and takes it out again when
-- the last one is left. Local accounts never go through SSSD.
-- FreeIPA domains are found but cannot be joined: Zoidberg has no
-- ipa-client-install. Samba's winbind is not offered either.

metadata({
	name = "realmd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "D-Bus service and tool for joining Active Directory domains",
	website = "https://www.freedesktop.org/software/realmd/",
	git = "https://gitlab.freedesktop.org/realmd/realmd",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stef Walter, Sumit Bose and the realmd developers",
		website = "https://www.freedesktop.org/software/realmd/",
	},
	bins = { "realm" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "realm" },
		hints = { dnf = "realmd", apt = "realmd" },
	},
	tags = { "c", "cli", "daemon", "dbus", "active-directory", "kerberos" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/realmd/realmd/-/archive/"
				.. version
				.. "/realmd-"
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
					"zoi:@core/docbook/xml",
					"zoi:@core/docbook/xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/intltool",
					"zoi:@core/krb5",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/openldap",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/xmlto",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/krb5",
			"zoi:@core/openldap:libs",
			"zoi:@core/polkit",
			"zoi:@core/systemd:libs",
			"zoi:@main/adcli",
			"zoi:@main/sssd",
		},
	},
})

local src = "realmd-" .. version

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && NOCONFIGURE=1 ./autogen.sh]], { SRC = src })
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--with-distro=defaults",
			"--with-systemd-unit-dir=/usr/lib/systemd/system",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src, { "DBUS_POLICY_DIR=/usr/share/dbus-1/system.d" })
	sh.run([[
		install -Dm644 "$PKGLUADIR/files/realmd-distro.conf" "$ROOT/usr/lib/realmd/realmd-distro.conf"
		install -Dm755 "$PKGLUADIR/files/parlex-logins" "$ROOT/usr/lib/realmd/parlex-logins"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	autotools.check(src)
	sh.run([[
		test -x "$ROOT/usr/bin/realm"
		test -f "$ROOT/usr/lib/systemd/system/realmd.service"
		test -f "$ROOT/usr/share/dbus-1/system-services/org.freedesktop.realmd.service"
		test -f "$ROOT/usr/share/dbus-1/system.d/org.freedesktop.realmd.conf"
		grep -q parlex-logins "$ROOT/usr/lib/realmd/realmd-distro.conf"
		# The logins are turned on and off again, leaving the files as they were.
		sh "$PKGLUADIR/files/parlex-logins.test" "$ROOT/usr/lib/realmd/parlex-logins"
	]])
	return true
end
