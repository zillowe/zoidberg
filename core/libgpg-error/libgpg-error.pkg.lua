local version = ZOI.VERSION or "1.62"
local sha512 = "4af42ce0f63883cb3ce235562d9a360ed71528473ff2ae6efddffe61ee4cbb7954c55909b4b770243971b9e3eef8eed363fcd326320a929b6fc447baa61375e4"
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys. Releases are signed by both Werner Koch and Niibe Yutaka;
-- one valid signature from this key is required.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"

metadata({
	name = "libgpg-error",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Support library for libgcrypt",
	website = "https://www.gnupg.org/related_software/libgpg-error/",
	license = "LGPL-2.1-or-later AND (BSD-3-Clause OR LGPL-2.1-or-later) AND FSFULLR AND GPL-2.0-or-later",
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
		"gpg-error",
		"gpgrt-config",
		"yat2m",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgpg-error.so.0" },
		hints = { dnf = "libgpg-error", pacman = "libgpg-error" },
	},
	tags = { "c", "library", "gnupg" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/curl",
					"zoi:@core/gcc",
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
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "libgpg-error-" .. version .. ".tar.bz2"
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.gnupg.org/ftp/gcrypt/libgpg-error" \
				"https://gnupg.org/ftp/gcrypt/libgpg-error"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "libgpg-error-$VER.tar.bz2"
		fetch "libgpg-error-$VER.tar.bz2.sig"
		echo "$SHA512  libgpg-error-$VER.tar.bz2" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "libgpg-error-$VER.tar.bz2"]], opts)
end

function build()
	cmd(
		[[
		cd "libgpg-error-$VER"
		./configure --prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libgpg-error-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("libgpg-error-" .. version .. "/COPYING")
	zlicense("libgpg-error-" .. version .. "/COPYING.LIB")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libgpg-error.so.0"
		test -f "$ROOT/usr/include/gpg-error.h"
		test -f "$ROOT/usr/lib/pkgconfig/gpg-error.pc"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/gpg-error" --version | grep -qF "$VER"
	]],
		opts
	)
	return true
end
