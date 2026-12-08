local version = ZOI.VERSION or "1.9.2"
local sha512 = "ecc9211d590993033bcefa92be0e7f85081de89b23b032f70cee0ba92439580c7a1df0d79af1de08e7fdad6e38965b15f210159e304d31f3c8b46efbbab75dfb"
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys. Releases are signed by both Werner Koch and Niibe Yutaka;
-- one valid signature from this key is required.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"

metadata({
	name = "libksba",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for working with X.509 certificates, CMS data and related objects",
	website = "https://www.gnupg.org/related_software/libksba/",
	-- The library is LGPLv3+ or GPLv2+; its tools and manual are GPLv3+
	-- (AUTHORS).
	license = "(LGPL-3.0-or-later OR GPL-2.0-or-later) AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GnuPG Project",
		website = "https://www.gnupg.org",
	},
	provides = { "libksba.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libksba.so.8" },
		hints = { dnf = "libksba", pacman = "libksba" },
	},
	tags = { "c", "library", "x509", "crypto" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libgpg-error",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/libgpg-error",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "libksba-" .. version .. ".tar.bz2"
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.gnupg.org/ftp/gcrypt/libksba" \
				"https://gnupg.org/ftp/gcrypt/libksba"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "libksba-$VER.tar.bz2"
		fetch "libksba-$VER.tar.bz2.sig"
		echo "$SHA512  libksba-$VER.tar.bz2" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "libksba-$VER.tar.bz2"]], opts)
end

function build()
	cmd(
		[[
		cd "libksba-$VER"
		./configure --prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libksba-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("libksba-" .. version .. "/COPYING")
	zlicense("libksba-" .. version .. "/COPYING.GPLv2")
	zlicense("libksba-" .. version .. "/COPYING.GPLv3")
	zlicense("libksba-" .. version .. "/COPYING.LGPLv3")
end

function test()
	cmd([[test -e "$ROOT/usr/lib/libksba.so.8"]], opts)
	return true
end
