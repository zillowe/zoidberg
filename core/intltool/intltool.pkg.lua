local version = ZOI.VERSION or "0.51.0"
-- The hash matches Gentoo's Manifest; its sha256 matches Arch Linux's
-- PKGBUILD.
local sha512 = "4c93cb26592ed0b1622d3b7800b5d6622ffa36f58ac73f2ef0bddfab522565fdfb8fa73d81914b9a202f1d62bc995a08960f8adb9f62c86918e75498e85fbfdf"

-- Upstream signs releases (Rodney Dawes, intltool's maintainer, key
-- 9EBD001680E8C8F9FAC61A9BE1A701D4C9DE75B5; listed as a valid key by Arch
-- Linux), but the key has no valid binding signature from the time of the
-- release, which Zoi's verifier (Sequoia's standard policy) rejects. The
-- pinned hash, checked as above, is the trust anchor.

metadata({
	name = "intltool",
	repo = "core",
	version = version,
	revision = "1",
	description = "The internationalization tool collection",
	website = "https://launchpad.net/intltool",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The intltool authors",
		website = "https://launchpad.net/intltool",
	},
	bins = {
		"intltool-extract",
		"intltool-merge",
		"intltool-prepare",
		"intltool-update",
		"intltoolize",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "intltoolize" },
		hints = { dnf = "intltool", pacman = "intltool" },
	},
	tags = { "perl", "build-tool", "i18n" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/perl/xml-parser",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/xml-parser",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		base="https://launchpad.net/intltool/trunk/$VER/+download"
		curl -sSfL --retry 3 --retry-all-errors "$base/intltool-$VER.tar.gz" -o "intltool-$VER.tar.gz"
		echo "$SHA512  intltool-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	-- Arch Linux's fixes: newer Perl, an atomic and race-free merge cache,
	-- and distcheck.
	cmd(
		[[
		tar -xf "intltool-$VER.tar.gz"
		cd "intltool-$VER"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "intltool-$VER"
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "intltool-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zdoc("intltool-" .. version .. "/doc/I18N-HOWTO")
	zlicense("intltool-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -x "$ROOT/usr/bin/intltoolize"
		test -f "$ROOT/usr/share/aclocal/intltool.m4"
	]],
		opts
	)
	return true
end
