local version = ZOI.VERSION or "1.8"
local sha512 = "34fdeea3d8a7a594d8fdbcc6d5d389b5c8e282e8e84c1491b1e51960c0fa007df6a1d62543f0107f0772f3215557d4b25c2a9c7067cb0ae2f8de7b4d63d09fb4"
-- Release signing key (Werner Koch, dist signing 2020), matches Arch Linux's
-- validpgpkeys. Releases are signed by both Werner Koch and Niibe Yutaka;
-- one valid signature from this key is required.
local signing_key = "6DAA6E64A76D2840571B4902528897B826403ADA"

metadata({
	name = "npth",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The new GNU portable threads library",
	website = "https://www.gnupg.org/software/npth/index.html",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GnuPG Project",
		website = "https://www.gnupg.org",
	},
	provides = { "libnpth.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnpth.so.0" },
		hints = { dnf = "npth", pacman = "npth" },
	},
	tags = { "c", "library", "threads" },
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
	local tarball = "npth-" .. version .. ".tar.bz2"
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.gnupg.org/ftp/gcrypt/npth" \
				"https://gnupg.org/ftp/gcrypt/npth"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "npth-$VER.tar.bz2"
		fetch "npth-$VER.tar.bz2.sig"
		echo "$SHA512  npth-$VER.tar.bz2" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- As Arch Linux: regenerate the build system with the current autotools.
	cmd(
		[[
		tar -xf "npth-$VER.tar.bz2"
		cd "npth-$VER"
		autoreconf -fiv
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "npth-$VER"
		./configure --prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "npth-$VER"
		make DESTDIR="$ROOT" install
		install -Dm644 README NEWS ChangeLog -t "$ROOT/usr/share/doc/npth/"
	]],
		opts
	)

	zlicense("npth-" .. version .. "/COPYING.LIB")
end

function test()
	cmd([[test -e "$ROOT/usr/lib/libnpth.so.0"]], opts)
	return true
end
