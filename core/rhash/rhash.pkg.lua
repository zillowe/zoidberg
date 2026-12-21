local version = ZOI.VERSION or "1.4.7"
-- The GitHub archive of the v<version> tag, which upstream signs.
local sha512 = "cfb5fa9ac35b991a3f17c1e45b03509112bd62b243c042d7d8e9f79a3f288ba5a66324335c86e2781ccb0426b31db846ff8f5ac6ad3b0c10c70d03e75ecab00b"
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
	sources = {
		{
			url = "https://github.com/rhash/RHash/archive/v" .. version .. "/rhash-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = "https://github.com/rhash/RHash/releases/download/v" .. version .. "/v" .. version .. ".tar.gz.asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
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
local opts = { check = true, env = { VER = version } }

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
	-- Upstream's tests of the tool and the library, as Arch Linux's check()
	-- runs them; then the staged rhash hashes a known input.
	cmd(
		[[
		make -C "RHash-$VER" test test-lib
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/rhash" --version | grep -qF "$VER"
		printf abc > rhash-test.txt
		"$ROOT/usr/bin/rhash" --sha256 rhash-test.txt | grep -q '^ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad '
		rm -f rhash-test.txt
	]],
		opts
	)
	return true
end
