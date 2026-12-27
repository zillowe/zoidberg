local version = ZOI.VERSION or "7.9"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball from samba.org; the hash matches Fedora's
-- sources file, Gentoo's Manifest and Alpine Linux's APKBUILD (sha512).
-- Upstream signs it (.asc) with the cifs-utils distribution key Arch
-- Linux lists (C699981A31F338706C817650DF5BA9D30642D5A0), whose bindings
-- are SHA-1 only, which Zoi's signature policy rejects (as are the other
-- two keys Arch lists), so it is pinned by hash.
local sha512 =
	"42034f9e50173eec859e3b65da5dd6f0aa905b881b8f145139e73fbca187dac8be350bc0944efc2cb0f0a0f16059abcbcae2a08d15908522d2eccf3dcad0d5ba"

-- The CIFS/SMB3 file system's user-space tools, as Arch Linux builds them:
-- mount.cifs (setuid root, as Arch) and mount.smb3, cifs.upcall (Kerberos
-- through krb5 and keyutils) and cifs.idmap with its winbind plugin
-- (libwbclient from @main/samba), cifscreds and its PAM module,
-- getcifsacl/setcifsacl, smbinfo and smb2-quota, the request-key
-- configuration and the manual pages (docutils); systemd support is on.
-- Arch's tweak to the Makefile (install the mount.smb3 link into DESTDIR)
-- changes Makefile.am, so autoreconf runs. Upstream has no test suite.

metadata({
	name = "cifs-utils",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "CIFS filesystem user-space tools",
	website = "https://wiki.samba.org/index.php/LinuxCIFS_utils",
	git = "https://git.samba.org/cifs-utils.git",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steve French, Jeff Layton, Pavel Shilovsky and the cifs-utils contributors",
		website = "https://wiki.samba.org/index.php/LinuxCIFS_utils",
	},
	bins = {
		"cifs.idmap",
		"cifs.upcall",
		"cifscreds",
		"getcifsacl",
		"mount.cifs",
		"mount.smb3",
		"setcifsacl",
		"smb2-quota",
		"smbinfo",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mount.cifs" },
		hints = { dnf = "cifs-utils", pacman = "cifs-utils", apt = "cifs-utils" },
	},
	tags = { "c", "cli", "smb", "cifs", "filesystem", "samba" },
	sources = {
		{
			url = "https://download.samba.org/pub/linux-cifs/cifs-utils/cifs-utils-" .. version .. ".tar.bz2",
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
					"zoi:@core/gcc",
					"zoi:@core/keyutils",
					"zoi:@core/krb5",
					"zoi:@core/libcap-ng",
					"zoi:@core/make",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/python/docutils",
					"zoi:@main/samba:libwbclient",
					"zoi:@main/talloc:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/keyutils",
			"zoi:@core/krb5",
			"zoi:@core/libcap-ng",
			"zoi:@core/pam",
			"zoi:@main/samba:libwbclient",
			"zoi:@main/talloc",
		},
		optional = {
			"zoi:@core/python: the smb2-quota and smbinfo scripts",
		},
	},
})

local src = "cifs-utils-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			sed -e 's|cd \$(ROOTSBINDIR)|cd $(DESTDIR)$(ROOTSBINDIR)|g' -i Makefile.am
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--sbindir=/usr/bin", "--enable-systemd" })
		autotools.make(src)
	end)
end

function package()
	autotools.install(src, { "ROOTSBINDIR=/usr/bin" })
	sh.run(
		[[
		install -Dm644 "$SRC/contrib/request-key.d/cifs.idmap.conf" -t "$ROOT/etc/request-key.d"
		install -Dm644 "$SRC/contrib/request-key.d/cifs.spnego.conf" -t "$ROOT/etc/request-key.d"
		# Setuid root as Arch Linux, but not setgid too: it needs no group.
		chmod u+s "$ROOT/usr/bin/mount.cifs"
		install -d "$ROOT/etc/cifs-utils"
		ln -s /usr/lib/cifs-utils/idmapwb.so "$ROOT/etc/cifs-utils/idmap-plugin"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[[
		out="$("$ROOT/usr/bin/mount.cifs" -V 2>&1 || true)"
		echo "$out" | grep -qF "$VER"
		test -u "$ROOT/usr/bin/mount.cifs"
		test -L "$ROOT/usr/bin/mount.smb3"
		readelf -d "$ROOT/usr/bin/cifs.upcall" | grep -q 'libkrb5'
		readelf -d "$ROOT/usr/lib/cifs-utils/idmapwb.so" | grep -q 'libwbclient'
		ls "$ROOT"/usr/lib/security/pam_cifscreds.so >/dev/null
		test -f "$ROOT/usr/share/man/man8/mount.cifs.8"
		test -f "$ROOT/etc/request-key.d/cifs.spnego.conf"
	]],
		{ VER = version }
	)
	return true
end
