local version = ZOI.VERSION or "1.1.7"
local sha512 = "4dc900ad6e74c4ce532df974287bd3d5382ccabcee9e61b7639071abae70c215a8dea04d1f5af6f0f431e5717bd98db12dc858b00b51f284a17b488ef648b73d"
-- Release signing key (Netfilter Core Team), matches Arch's validpgpkeys.
local signing_key = "8C5F7146A1757A65E2422A94D70D1A666ACF2B21"

metadata({
	name = "nftables",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Netfilter tables userspace tools",
	website = "https://www.netfilter.org/projects/nftables/",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Netfilter Project",
		website = "https://www.netfilter.org",
	},
	bins = {
		"nft",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnftables.so.1" },
		hints = { dnf = "nftables", pacman = "nftables" },
	},
	backup = {
		"${usrroot}/etc/nftables.conf",
	},
	tags = { "c", "cli", "firewall", "networking" },
	sources = {
		{
			url = "https://www.netfilter.org/projects/nftables/files/nftables-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gmp",
					"zoi:@core/jansson",
					"zoi:@core/libmnl",
					"zoi:@core/libnftnl",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
					"zoi:@core/tar",
					-- unshare, for test()'s network namespace.
					"zoi:@core/util-linux",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/jansson",
			"zoi:@core/libmnl",
			"zoi:@core/libnftnl",
			"zoi:@core/readline",
		},
	},
})

-- A restart loads /etc/nftables.conf again, and rules added since would be
-- lost.
service({
	units = {
		systemd = { "nftables.service" },
	},
	restart = false,
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Options as Arch (minus --disable-python, which 1.1.7's configure no
	-- longer has; xtables translation is disabled explicitly). The release
	-- tarball ships the man pages prebuilt, so asciidoc is not needed. Arch
	-- builds the Python bindings separately as a wheel; they are skipped
	-- here (no Python runtime dependency).
	cmd(
		[[
		cd "nftables-$VER"
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--sysconfdir=/usr/share \
			--disable-static \
			--with-json \
			--with-cli=readline \
			--without-xtables \
			--disable-debug
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "nftables-$VER" DESTDIR="$ROOT" install
		# Basic safe firewall config and service, from Arch's package.
		install -Dm644 "$PKGLUADIR/files/nftables.conf" "$ROOT/etc/nftables.conf"
		install -Dm644 "$PKGLUADIR/files/nftables.service" "$ROOT/usr/lib/systemd/system/nftables.service"
	]],
		opts
	)
	zlicense("nftables-" .. version .. "/COPYING")
end

function test()
	-- The staged nft in a network namespace of its own (as an unprivileged
	-- user namespace's root, so the host's firewall is never touched): the
	-- shipped nftables.conf loads, lists back (also as JSON), and a broken
	-- ruleset is rejected. A container that refuses user namespaces skips
	-- this part, saying so.
	cmd(
		[[
		test -e "$ROOT/usr/lib/libnftables.so.1"
		test -f "$ROOT/usr/include/nftables/libnftables.h"
		test -f "$ROOT/usr/lib/pkgconfig/libnftables.pc"
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		N="$ROOT/usr/bin/nft"
		"$N" --version | grep -qF "v$VER"
		if ! unshare -rn true 2>/dev/null; then
			echo "nftables: no user namespaces here, ruleset checks skipped" >&2
			exit 0
		fi
		w="$(mktemp -d "$PWD/nft-test.XXXXXX")"
		unshare -rn sh -c '
			"$1" -f "$2"
			"$1" list ruleset > "$3/list"
			"$1" -j list ruleset > "$3/json"
		' sh "$N" "$ROOT/etc/nftables.conf" "$w"
		grep -q 'chain input' "$w/list"
		grep -q 'policy drop' "$w/list"
		grep -q '"family": "inet"' "$w/json"
		printf 'table inet t { chain c { bogus } }\n' > "$w/bad.nft"
		if unshare -rn "$N" -c -f "$w/bad.nft" 2>/dev/null; then
			echo "nft accepted a broken ruleset" >&2
			exit 1
		fi
		rm -rf "$w"
	]],
		opts
	)
	return true
end
