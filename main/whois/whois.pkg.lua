local version = ZOI.VERSION or "5.6.6"
local sha512 = "eaf347cf4ed7154f5b431e895f86ce0340fc3893928d8509bf9389461e7721ed51efd89407f457ee92f6283ab9e11fc1db41c463681d57f102199479ce427601"
-- Upstream publishes no release tarballs, only signed git tags (Arch Linux
-- builds the tag, checking Marco d'Itri's signature on it). This is
-- GitHub's archive of the tag, pinned by hash; a tag signature cannot be
-- checked against an archive, so there is no verifySignature. The hash
-- matches Gentoo's Manifest (sha512 and BLAKE2B).

metadata({
	name = "whois",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Intelligent WHOIS client",
	website = "https://github.com/rfc1036/whois",
	git = "https://github.com/rfc1036/whois",
	-- Arch Linux lists "GPL"; the sources say GPL-2.0-or-later.
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marco d'Itri",
		website = "https://github.com/rfc1036/whois",
	},
	bins = { "whois", "mkpasswd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "whois" },
		hints = { dnf = "whois", pacman = "whois" },
	},
	backup = {
		"${usrroot}/etc/whois.conf",
	},
	tags = { "c", "cli", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- Its pkg-config file gives the completions directory.
					"zoi:@core/bash-completion",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libidn2",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					-- Generates the server tables from the lists.
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libidn2",
			"zoi:@core/libxcrypt",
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
			"https://github.com/rfc1036/whois/archive/refs/tags/v$VER.tar.gz" \
			-o "whois-$VER.tar.gz"
		echo "$SHA512  whois-$VER.tar.gz" | sha512sum -c -
		tar -xf "whois-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD: /etc/whois.conf and iconv support (libidn2
	-- and libxcrypt are found through pkg-config).
	cmd(
		[[
		cd "whois-$VER"
		make \
			CONFIG_FILE=/etc/whois.conf \
			CFLAGS="${CFLAGS:--O2} ${CPPFLAGS:-}" \
			HAVE_ICONV=1
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "whois-$VER"
		make prefix=/usr DESTDIR="$ROOT" install
		install -Dm644 whois.conf -t "$ROOT/etc"
	]],
		opts
	)

	zlicense("whois-" .. version .. "/COPYING")
end

function test()
	-- No network lookups: the version and an offline mkpasswd hash.
	cmd(
		[[
		"$ROOT/usr/bin/whois" --version | grep -q "$VER"
		"$ROOT/usr/bin/mkpasswd" -m sha512crypt -S zoidberg secret | grep -q '^\$6\$zoidberg\$'
	]],
		opts
	)
	return true
end
