local version = ZOI.VERSION or "2.3.1"
local sha512 = "8af9de2977422b223b4b596bd70f790d6c5a1f41b2c19ff0717356b82e0b449f1bf601d0f7b7d9d65186ba182acfb57cf34975461db6feb5e1c4e29bbe858d66"
-- The hash matches Gentoo's Manifest (sha512).
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"

-- As Arch Linux's gpgme, only the C library and its tools: Arch Linux
-- builds the C++ (gpgmepp), Qt (qgpgme) and Python (python-gpg) bindings
-- as separate packages from their own sources.
metadata({
	name = "gpgme",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "C wrapper library for GnuPG",
	website = "https://www.gnupg.org/related_software/gpgme/",
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GnuPG Project",
		website = "https://www.gnupg.org",
	},
	bins = {
		"gnupg-key-manage",
		"gpgme-json",
		"gpgme-tool",
	},
	provides = { "libgpgme.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgpgme.so.45" },
		hints = { dnf = "gpgme", pacman = "gpgme" },
	},
	tags = { "c", "library", "crypto", "pgp" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gnupg",
					"zoi:@core/libassuan",
					"zoi:@core/libgpg-error",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gnupg",
			"zoi:@core/libassuan",
			"zoi:@core/libgpg-error",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "gpgme-" .. version .. ".tar.bz2"
	-- The release tarball (Arch Linux builds the signed git tag; the
	-- tarball is the same release with its generated files included, so
	-- Arch's autoreconf is not needed).
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.gnupg.org/ftp/gcrypt/gpgme" \
				"https://gnupg.org/ftp/gcrypt/gpgme"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "gpgme-$VER.tar.bz2"
		fetch "gpgme-$VER.tar.bz2.sig"
		echo "$SHA512  gpgme-$VER.tar.bz2" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "gpgme-$VER.tar.bz2"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD; the libtool edit prevents
	-- overlinking.
	cmd(
		[[
		cd "gpgme-$VER"
		./configure \
			--prefix=/usr \
			--disable-fd-passing \
			--disable-static \
			--disable-gpgsm-test
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- As Arch Linux, without the GLib pkg-config file nothing uses.
	cmd(
		[[
		cd "gpgme-$VER"
		make DESTDIR="$ROOT" install
		rm "$ROOT/usr/lib/pkgconfig/gpgme-glib.pc"
	]],
		opts
	)

	local src = "gpgme-" .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
	zlicense(src .. "/LICENSES", "MIT.txt")
end

function test()
	cmd(
		[[
		test -L "$ROOT/usr/lib/libgpgme.so"
		test -f "$ROOT/usr/include/gpgme.h"
		test -f "$ROOT/usr/lib/pkgconfig/gpgme.pc"
		test -x "$ROOT/usr/bin/gpgme-tool"
	]],
		opts
	)
	return true
end
