local version = ZOI.VERSION or "1.26"
-- The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 = "df99d7c9ce932486aec64fe9f9c378a9f98300deac6f6065c9543006cf35daeb52b419316d4672c182acbd0c8105388267947dfc9267965697d521259d59a0ad"

-- Upstream signs releases (Antonio Diaz Diaz, lzip's author, key
-- 1E5AEE0B18C0DEB45D64AA0325B62C9821501AA0; listed as a valid key by Arch
-- Linux), but the key is bound only with SHA-1 self-signatures, which Zoi's
-- verifier (Sequoia's standard policy) rejects. The pinned hash, checked as
-- above, is the trust anchor.

metadata({
	name = "lzip",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A lossless data compressor based on the LZMA algorithm",
	website = "https://www.nongnu.org/lzip/lzip.html",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Antonio Diaz Diaz",
		website = "https://www.nongnu.org/lzip/lzip.html",
	},
	bins = { "lzip" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "lzip" },
		hints = { dnf = "lzip", pacman = "lzip" },
	},
	tags = { "cpp", "cli", "compression" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		# Gentoo's distfile directory is BLAKE2b(file name)[:2]; update it on bumps.
		fetch() {
			for base in \
				"https://download.savannah.gnu.org/releases/lzip" \
				"https://download-mirror.savannah.gnu.org/releases/lzip" \
				"https://distfiles.gentoo.org/distfiles/93"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "${2:-$1}" && return 0
			done
			return 1
		}
		fetch "lzip-$VER.tar.gz" "lzip-$VER.tar.gz"
		echo "$SHA512  lzip-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd([[tar -xf "lzip-$VER.tar.gz"]], opts)
end

function build()
	cmd(
		[[
		cd "lzip-$VER"
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "lzip-$VER"
		make DESTDIR="$ROOT" install install-man
	]],
		opts
	)
	zlicense("lzip-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/lzip" --version | grep -F "$VER"
	]],
		opts
	)
	return true
end
