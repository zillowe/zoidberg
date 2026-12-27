local version = ZOI.VERSION or "375"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's PKGBUILD (sha256).
local sha256 = "54dd59acf2183dd3e2f35c6417572d2aa68b4528b3c28aa91eb07da4def557bd"

-- Cockpit, a web console for a server: services, logs, storage, network,
-- accounts, updates and a terminal, in a browser on port 9090. Split as Arch
-- Linux splits it:
--   main:       the web server, the bridge and the system pages
--   storaged:   the storage pages (udisks2)
--   packagekit: the updates and applications pages (PackageKit: zoid)
-- Differences from Arch Linux:
-- - The pages are the ones upstream builds into the tarball, as RHEL ships
--   them, so neither Node.js nor the 37 MB of its modules is needed. So are
--   the manual pages.
-- - No pcp: the metrics page shows current values, without a history.
-- As Arch Linux, the SELinux, sosreport and kdump pages are left out (their
-- tools are not packaged), and root cannot sign in
-- (/etc/cockpit/disallowed-users). It does not start by itself:
-- `zoi service enable cockpit`.

metadata({
	name = "cockpit",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Web console for Linux servers",
	website = "https://cockpit-project.org/",
	git = "https://github.com/cockpit-project/cockpit",
	license = "LGPL-2.1-or-later AND GPL-3.0-or-later AND MIT AND CC-BY-SA-3.0 AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Cockpit project",
		website = "https://cockpit-project.org/",
	},
	sub_packages = { "main", "storaged", "packagekit" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cockpit-bridge" },
		storaged = {},
		packagekit = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/cockpit/disallowed-users",
			"${usrroot}/etc/pam.d/cockpit",
		},
		storaged = {},
		packagekit = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
			commands = { "cockpit-bridge" },
			hints = { dnf = "cockpit", pacman = "cockpit", apt = "cockpit" },
		},
		storaged = {
			hints = { dnf = "cockpit-storaged", pacman = "cockpit-storaged", apt = "cockpit-storaged" },
		},
		packagekit = {
			hints = { dnf = "cockpit-packagekit", pacman = "cockpit-packagekit", apt = "cockpit-packagekit" },
		},
	},
	tags = { "c", "python", "javascript", "daemon", "web", "server", "administration" },
	sources = {
		{
			url = "https://github.com/cockpit-project/cockpit/releases/download/"
				.. version
				.. "/cockpit-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnutls",
					"zoi:@core/json-glib:dev",
					"zoi:@core/krb5",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					"zoi:@core/openssh",
					"zoi:@core/openssl",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/pip",
					"zoi:@core/systemd",
					"zoi:@main/glib-networking",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- pwscore, for the strength of new passwords.
					"zoi:@core/libpwquality",
					-- ssh-agent, for keys unlocked at login.
					"zoi:@core/openssh",
					-- The certificate it makes for itself.
					"zoi:@core/openssl",
					"zoi:@core/bash",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/json-glib",
					"zoi:@core/krb5",
					"zoi:@core/libxcrypt",
					"zoi:@core/pam",
					"zoi:@core/python",
					"zoi:@core/shadow",
					"zoi:@core/systemd",
					"zoi:@main/glib-networking",
				},
				optional = {
					"zoi:@core/networkmanager:the networking page",
					"zoi:@core/polkit:administrator access",
					"zoi:@core/sudo:administrator access",
					"zoi:@main/cockpit:storaged:the storage page",
					"zoi:@main/cockpit:packagekit:the updates and applications pages",
					"zoi:@main/realmd:to join a domain",
					"zoi:@main/sssd:to sign in with a client certificate",
				},
			},
			storaged = {
				required = {
					"zoi:@core/python",
					"zoi:@main/cockpit",
					"zoi:@main/python/dbus-python",
					"zoi:@main/udisks2",
				},
				optional = {
					"zoi:@main/udisks2:btrfs:Btrfs volumes",
					"zoi:@main/udisks2:lvm2:LVM volume groups",
				},
			},
			packagekit = {
				required = {
					"zoi:@core/python",
					"zoi:@core/zoi:zoid",
					"zoi:@main/cockpit",
				},
			},
		},
	},
})

-- The socket starts cockpit.service when a browser connects.
service({
	units = {
		systemd = { "cockpit.socket" },
	},
})

local src = "cockpit-" .. version
local storaged_files = {
	"usr/share/cockpit/storaged",
	"usr/share/metainfo/org.cockpit_project.cockpit_storaged.metainfo.xml",
}
local packagekit_files = {
	"usr/share/cockpit/apps",
	"usr/share/cockpit/packagekit",
}
-- Pages whose tools Zoidberg does not have.
local unused_files = {
	"usr/share/cockpit/kdump",
	"usr/share/cockpit/selinux",
	"usr/share/cockpit/sosreport",
	"usr/share/icons/hicolor/64x64/apps/cockpit-sosreport.png",
	"usr/share/metainfo/org.cockpit_project.cockpit_kdump.metainfo.xml",
	"usr/share/metainfo/org.cockpit_project.cockpit_selinux.metainfo.xml",
	"usr/share/metainfo/org.cockpit_project.cockpit_sosreport.metainfo.xml",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--libdir=/usr/lib",
			"--libexecdir=/usr/lib/cockpit",
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-dependency-tracking",
			"--disable-silent-rules",
			"--disable-doc",
			"--with-admin-group=wheel",
			"--with-pamdir=/usr/lib/security",
			"--with-systemdunitdir=/usr/lib/systemd/system",
		})
		-- make bundles the pages again when a source is newer than them. Only
		-- the pages are touched: with other times on the sources, make would
		-- run upstream's automake version again.
		sh.run(
			[[
			cd "$SRC"
			test -f dist/static/manifest.json
			find dist -exec touch {} +
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	if sub == "main" then
		files.remove(storaged_files)
		files.remove(packagekit_files)
		files.remove(unused_files)
		-- firewalld has the cockpit service itself.
		sh.run(
			[[
			rm -rf "$ROOT/usr/lib/firewalld" "$ROOT/usr/src"
			install -Dm644 "$PKGLUADIR/files/cockpit.pam" "$ROOT/etc/pam.d/cockpit"
			install -Dm644 "$PKGLUADIR/files/disallowed-users" "$ROOT/etc/cockpit/disallowed-users"
			install -d "$ROOT/etc/cockpit/ws-certs.d" "$ROOT/etc/cockpit/machines.d"
			for m in "$SRC"/doc/output/man/*.[158]; do
				install -Dm644 "$m" "$ROOT/usr/share/man/man${m##*.}/${m##*/}"
			done
		]],
			{ SRC = src }
		)
	elseif sub == "storaged" then
		files.keep(storaged_files)
	elseif sub == "packagekit" then
		files.keep(packagekit_files)
	end

	zlicense(src .. "/LICENSES/LGPL-2.1.txt")
	zlicense(src .. "/LICENSES/GPL-3.0.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged programs, units and pages; the bridge finds the pages.
		main = [[
			for f in cockpit-ws cockpit-tls cockpit-session cockpit-askpass cockpit-certificate-ensure; do
				test -x "$ROOT/usr/lib/cockpit/$f" || { echo "missing: $f" >&2; exit 1; }
			done
			"$ROOT/usr/lib/cockpit/cockpit-ws" --version | grep -qF "$VER"
			test -f "$ROOT/usr/lib/security/pam_ssh_add.so"
			test -f "$ROOT/usr/lib/systemd/system/cockpit.socket"
			test -f "$ROOT/usr/lib/tmpfiles.d/cockpit-ws.conf"
			grep -qx root "$ROOT/etc/cockpit/disallowed-users"
			grep -q wheel "$ROOT/usr/share/polkit-1/actions/org.cockpit-project.cockpit-bridge.policy" ||
				test -f "$ROOT/usr/share/polkit-1/actions/org.cockpit-project.cockpit-bridge.policy"
			ls "$ROOT"/usr/share/man/man8/cockpit-ws.8* >/dev/null
			site="$(echo "$ROOT"/usr/lib/python3*/site-packages)"
			XDG_DATA_DIRS="$ROOT/usr/share" XDG_DATA_HOME=/nonexistent PYTHONPATH="$site" \
				python3 -c 'from cockpit.bridge import main; main()' --packages >pages
			for p in shell system users; do
				grep -q "^$p" pages || { cat pages; exit 1; }
			done
		]],
		storaged = [[
			test -f "$ROOT/usr/share/cockpit/storaged/manifest.json"
			! test -e "$ROOT/usr/share/cockpit/shell"
		]],
		packagekit = [[
			test -f "$ROOT/usr/share/cockpit/packagekit/manifest.json"
			test -f "$ROOT/usr/share/cockpit/apps/manifest.json"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
