local version = ZOI.VERSION or "6.9.10"
local sha512 = "f7cf33008ca0181322fb8efc8e6bb67a1f81677095a33d88134781b804e6a9fbf675f05789d762fdd3d9f0171f8dc4c2e960c2b6a09ddd03bfd35a5ab0920317"
-- Upstream does not sign its releases; the tarball is pinned by hash. The
-- hash matches Gentoo's Manifest (sha512) and Arch Linux's PKGBUILD (sha256).

metadata({
	name = "oniguruma",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A regular expressions library",
	website = "https://github.com/kkos/oniguruma",
	git = "https://github.com/kkos/oniguruma",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "K.Kosako",
		website = "https://github.com/kkos/oniguruma",
	},
	bins = { "onig-config" },
	provides = { "libonig.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libonig.so.5" },
		hints = { dnf = "oniguruma", pacman = "oniguruma" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "regex" },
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
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/kkos/oniguruma/releases/download/v$VER/onig-$VER.tar.gz" \
			-o "onig-$VER.tar.gz"
		echo "$SHA512  onig-$VER.tar.gz" | sha512sum -c -
		tar -xf "onig-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "onig-$VER"
		./configure \
			--prefix=/usr \
			--enable-shared \
			--disable-static \
			--enable-binary-compatible-posix-api=yes
		make
		make all-test
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "onig-$VER"
		make DESTDIR="$ROOT" install
		install -Dm644 doc/* -t "$ROOT/usr/share/doc/oniguruma"
		# Libtool archives are not shipped (as with Arch's !libtool).
		rm -f "$ROOT"/usr/lib/libonig.la
	]],
		opts
	)

	zlicense("onig-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libonig.so"
		"$ROOT/usr/bin/onig-config" --version | grep -qx "$VER"
	]],
		opts
	)
	return true
end
