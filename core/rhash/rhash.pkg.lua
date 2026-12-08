local version = ZOI.VERSION or "1.4.6"
-- The GitHub archive of the v<version> tag, which upstream signs. The hash
-- matches Arch Linux's PKGBUILD and Gentoo's Manifest.
local sha512 = "c125b71ec36cce2ec31057239cac8b987555f5e3b152dacb6386b905f8cc4d449c1de5b53e5a5206a2d87975681225c9b54e5826c10ffd91b3440f8595d22b15"
-- Release signing key (Aleksey Kravchenko), RHash's author; listed as a
-- valid key by Arch Linux.
local signing_key = "2875F6B1C2D27A4F0C8AF60B2A714497E37363AE"

metadata({
	name = "rhash",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utility and library for computing and checking hash sums",
	website = "https://rhash.sourceforge.io/",
	git = "https://github.com/rhash/RHash",
	license = "0BSD",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aleksey Kravchenko",
		website = "https://rhash.sourceforge.io/",
	},
	bins = {
		"rhash",
		"sfv-hash",
		"has160-hash",
		"gost12-256-hash",
		"gost12-512-hash",
		"edonr256-hash",
		"edonr512-hash",
		"tiger-hash",
		"tth-hash",
		"whirlpool-hash",
		"ed2k-link",
		"magnet-link",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "librhash.so.1" },
		hints = { dnf = "rhash", pacman = "rhash" },
	},
	backup = { "${usrroot}/etc/rhashrc" },
	tags = { "c", "library", "cli", "hash" },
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
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "rhash-" .. version .. ".tar.gz"
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/rhash/RHash/archive/v$VER/rhash-$VER.tar.gz" \
			-o "rhash-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/rhash/RHash/releases/download/v$VER/v$VER.tar.gz.asc" \
			-o "rhash-$VER.tar.gz.asc"
		echo "$SHA512  rhash-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "rhash-$VER.tar.gz"]], opts)
end

function build()
	cmd(
		[[
		cd "RHash-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--extra-cflags="${CFLAGS:-}" \
			--extra-ldflags="${LDFLAGS:-}"
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "RHash-$VER"
		make DESTDIR="$ROOT" install
		make -C librhash DESTDIR="$ROOT" \
			install-lib-headers \
			install-lib-shared \
			install-so-link
	]],
		opts
	)
	zlicense("RHash-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/rhash" --version | grep -F "$VER"
	]],
		opts
	)
	return true
end
