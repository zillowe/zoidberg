local version = ZOI.VERSION or "14.9.25"
local sha512 = "a0fdcc6af0bbf0611f3e6e20ad81e2a44a0e610d896a3227d2ebf83e78e28faa9414edb79978c88ad396fe804717a5df55728c5a54b0432dca95769ad667950e"
-- Upstream signs releases with a subkey whose binding to Steffen Nurpmeso's
-- key (EE19E1C1F2F7054F8D3954D8308964B51883A0DD, as listed by Arch Linux)
-- is a SHA-1 signature, which Zoi's signature policy (Sequoia's standard
-- policy) rejects. The release is pinned by the hash instead, which Gentoo's
-- Manifest, Fedora's and Alpine's checksums all list.

metadata({
	name = "s-nail",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Environment for sending and receiving mail",
	website = "https://www.sdaoden.eu/code.html#s-nail",
	-- As Fedora's SPDX expression (Arch lists a custom BSD license).
	license = "ISC AND BSD-4-Clause-UC AND BSD-3-Clause AND HPND-sell-variant",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steffen Nurpmeso and the s-nail contributors",
		website = "https://www.sdaoden.eu/code.html#s-nail",
	},
	bins = { "mail", "mailx" },
	provides = { "mailx" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mail" },
		hints = { dnf = "s-nail", pacman = "s-nail" },
	},
	backup = {
		"${usrroot}/etc/mail.rc",
	},
	tags = { "c", "cli", "email" },
	sources = {
		{
			url = "https://www.sdaoden.eu/downloads/s-nail-" .. version .. ".tar.xz",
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
					"zoi:@core/krb5",
					"zoi:@core/libidn2",
					"zoi:@core/make",
					"zoi:@core/openssl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/krb5",
			"zoi:@core/libidn2",
			"zoi:@core/openssl",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- The release tarball (Arch Linux builds the signed git tag).
	cmd(
		[[
		cd "s-nail-$VER"
		# Upstream commit e18fd337, which Arch Linux applies: builds with
		# OpenSSL 4.
		patch -Np1 -i "$PKGLUADIR/patches/e18fd33710c13947c702143cc3d5a6464ba57019.patch"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: the program is installed as
	-- mail, with the system mail spool in /var/spool/mail.
	cmd(
		[[
		cd "s-nail-$VER"
		export CFLAGS="${CFLAGS:-} ${CPPFLAGS:-}"
		make \
			VAL_PREFIX=/usr \
			VAL_SYSCONFDIR=/etc \
			VAL_LIBEXECDIR=/usr/lib \
			VAL_MAIL=/var/spool/mail \
			VAL_SID= VAL_MAILX=mail \
			OPT_AUTOCC=0 \
			config
		make build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "s-nail-$VER"
		make DESTDIR="$ROOT" install
		ln -sf mail "$ROOT/usr/bin/mailx"
		ln -sf mail.1 "$ROOT/usr/share/man/man1/mailx.1"
	]],
		opts
	)

	zlicense("s-nail-" .. version .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux's check() runs them (moved here from
	-- build()); then the staged mail sends a message to a file, read back.
	cmd(
		[[
		make -C "s-nail-$VER" test
		"$ROOT/usr/bin/mail" -V | grep -qF "$VER"
		w="$(mktemp -d "$PWD/s-nail-test.XXXXXX")"
		echo 'Zoidberg was here.' | MAILRC=/dev/null "$ROOT/usr/bin/mail" -n -:/ \
			-Sexpandaddr -s 'zoi test' "$w/mbox"
		grep -q '^Subject: zoi test' "$w/mbox"
		grep -qx 'Zoidberg was here.' "$w/mbox"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
