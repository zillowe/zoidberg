local version = ZOI.VERSION or "0.36.2"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (Launchpad); the hash matches Gentoo's
-- Manifest and Alpine Linux's APKBUILD (SHA512), and the tarball is checked
-- against its signature, made with the key Arch Linux lists (Jamie
-- Strandboge's). Arch Linux builds the same release from the signed git
-- tag.
local sha512 =
	"43c5f31c98681e006b821f30e3d729eec0bbe21eeea833916b6ab18899201e5e243e5077ace32480b2a222b69b2c383ff95b7a50241053d025d68f34c25cd60b"
local signing_keys = { "4C20C06B5D8BDE688854D28A51DBDC58CC559573" }

-- UFW, the Uncomplicated Firewall (a netfilter front end over iptables),
-- as Arch Linux builds it: its three patches (patches/: the state
-- directory and program in /usr/lib and /usr/bin, iptables looked up in
-- /usr/bin, and TCP selective acknowledgements left to the kernel's
-- default), its systemd unit (files/ufw.service), the bash completion, the
-- rule files readable, and the untranslated message catalogs removed (as
-- Arch Linux). Plasma's firewall settings (@main/kde/plasma-firewall) use
-- it as a backend. Upstream's test suite needs a writable iptables and
-- root (Arch Linux does not run it); test() checks the staged files and
-- the installed module.

metadata({
	name = "ufw",
	repo = "main",
	version = version,
	revision = "1",
	description = "Uncomplicated and easy to use CLI tool for managing a netfilter firewall",
	website = "https://launchpad.net/ufw",
	git = "https://git.launchpad.net/ufw",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jamie Strandboge and the UFW contributors",
		website = "https://launchpad.net/ufw",
	},
	bins = { "ufw" },
	backup = {
		"${usrroot}/etc/ufw/before.rules",
		"${usrroot}/etc/ufw/before6.rules",
		"${usrroot}/etc/ufw/after.rules",
		"${usrroot}/etc/ufw/after6.rules",
		"${usrroot}/etc/ufw/ufw.conf",
		"${usrroot}/etc/ufw/user.rules",
		"${usrroot}/etc/ufw/user6.rules",
		"${usrroot}/etc/ufw/sysctl.conf",
		"${usrroot}/etc/default/ufw",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ufw" },
		hints = { dnf = "ufw", pacman = "ufw", apt = "ufw" },
	},
	tags = { "python", "firewall", "iptables", "netfilter", "security" },
	sources = {
		{
			url = "https://launchpad.net/ufw/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/+download/ufw-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/iptables",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/iptables",
			"zoi:@core/python",
		},
	},
})

local src = "ufw-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/01-move-from-lib-to-usr-lib.patch"
			patch -Np1 -i "$PKGLUADIR/patches/02-correct-iptables-location.patch"
			patch -Np1 -i "$PKGLUADIR/patches/03-tcp-selective-acks.patch"
			# Zoi's source bundle drops this empty directory, which setup.py
			# installs. The file keeps it from making the message catalogs,
			# which are not packaged.
			mkdir -p locales/mo
			touch locales/mo/none
		]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		python3 setup.py install --root="$ROOT"
		install -Dm644 shell-completion/bash "$ROOT/usr/share/bash-completion/completions/ufw"
		install -Dm644 "$PKGLUADIR/files/ufw.service" "$ROOT/usr/lib/systemd/system/ufw.service"
		chmod 644 "$ROOT"/etc/ufw/*.rules
		rm -rf "$ROOT/usr/share/ufw/messages"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged program, its state directory and module, with Arch
	-- Linux's paths substituted in.
	sh.run(
		[[
		test -x "$ROOT/usr/bin/ufw"
		test ! -e "$ROOT/usr/sbin/ufw"
		test -x "$ROOT/usr/lib/ufw/ufw-init"
		test -f "$ROOT/etc/ufw/before.rules"
		test -f "$ROOT/etc/default/ufw"
		test -f "$ROOT/usr/lib/systemd/system/ufw.service"
		sp="$(python3 -c "import sysconfig; print(sysconfig.get_path('purelib'))")"
		PYTHONPATH="$ROOT$sp" python3 -c '
import sys
import ufw.common, ufw.frontend, ufw.backend_iptables
assert ufw.common.state_dir == "/usr/lib/ufw", ufw.common.state_dir
assert ufw.common.iptables_dir == "/usr/bin", ufw.common.iptables_dir
assert ufw.common.programName == "ufw"
'
	]]
	)
	return true
end
