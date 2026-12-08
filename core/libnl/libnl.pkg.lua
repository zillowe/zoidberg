local version = ZOI.VERSION or "3.12.0"
local sha512 = "6230b8cab608355346030cf32f37c43983b1d1b632cb7677ae383d4f2369b4a3773b35d2d51007d3b9c16f333aaf351682c4602b3d229cd602eec5ad53efd6f3"
-- Release signing key (Thomas Haller), one of those Arch Linux lists. The
-- hash matches Gentoo's Manifest (sha512).
local signing_key = "67DA3FAEBAE276BA58FC6CE314F18A98993AECD5"
-- Upstream tags releases as libnl<major>_<minor>_<patch>.
local tag = "libnl" .. string.gsub(version, "%.", "_")

metadata({
	name = "libnl",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for applications dealing with netlink sockets",
	website = "https://github.com/thom311/libnl/",
	git = "https://github.com/thom311/libnl",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Graf, Thomas Haller and the libnl contributors",
		website = "https://github.com/thom311/libnl",
	},
	bins = {
		"genl-ctrl-list",
		"idiag-socket-details",
		"nf-ct-add",
		"nf-ct-events",
		"nf-ct-list",
		"nf-exp-add",
		"nf-exp-delete",
		"nf-exp-list",
		"nf-log",
		"nf-monitor",
		"nf-queue",
		"nl-addr-add",
		"nl-addr-delete",
		"nl-addr-list",
		"nl-class-add",
		"nl-class-delete",
		"nl-class-list",
		"nl-classid-lookup",
		"nl-cls-add",
		"nl-cls-delete",
		"nl-cls-list",
		"nl-fib-lookup",
		"nl-link-enslave",
		"nl-link-ifindex2name",
		"nl-link-list",
		"nl-link-name2ifindex",
		"nl-link-release",
		"nl-link-set",
		"nl-link-stats",
		"nl-list-caches",
		"nl-list-sockets",
		"nl-monitor",
		"nl-neigh-add",
		"nl-neigh-delete",
		"nl-neigh-list",
		"nl-neightbl-list",
		"nl-nh-list",
		"nl-pktloc-lookup",
		"nl-qdisc-add",
		"nl-qdisc-delete",
		"nl-qdisc-list",
		"nl-route-add",
		"nl-route-delete",
		"nl-route-get",
		"nl-route-list",
		"nl-rule-list",
		"nl-tctree-list",
		"nl-util-addr",
	},
	provides = {
		"libnl-3.so",
		"libnl-cli-3.so",
		"libnl-genl-3.so",
		"libnl-idiag-3.so",
		"libnl-nf-3.so",
		"libnl-route-3.so",
		"libnl-xfrm-3.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = {
			"libnl-3.so.200",
			"libnl-cli-3.so.200",
			"libnl-genl-3.so.200",
			"libnl-idiag-3.so.200",
			"libnl-nf-3.so.200",
			"libnl-route-3.so.200",
			"libnl-xfrm-3.so.200",
		},
		hints = { dnf = "libnl3 libnl3-cli", pacman = "libnl" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	backup = {
		"${usrroot}/etc/libnl/classid",
		"${usrroot}/etc/libnl/pktloc",
	},
	tags = { "c", "library", "netlink", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/curl",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TAG = tag, SHA512 = sha512 } }

function prepare()
	local tarball = "libnl-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://github.com/thom311/libnl/releases/download/$TAG"
		curl -sSfL --retry 3 --retry-all-errors "$base/libnl-$VER.tar.gz" -o "libnl-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/libnl-$VER.tar.gz.sig" -o "libnl-$VER.tar.gz.sig"
		echo "$SHA512  libnl-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "libnl-$VER.tar.gz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (which builds the signed git tag
	-- and so runs autogen.sh first; the release tarball ships its configure).
	cmd(
		[[
		cd "libnl-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--sbindir=/usr/bin \
			--disable-static
		make
		make check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "libnl-$VER" DESTDIR="$ROOT" install
		# Libtool archives are not shipped (as with Arch's !libtool).
		find "$ROOT/usr/lib" -name '*.la' -delete
	]],
		opts
	)

	zlicense("libnl-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		for lib in libnl-3 libnl-cli-3 libnl-genl-3 libnl-idiag-3 libnl-nf-3 libnl-route-3 libnl-xfrm-3; do
			test -e "$ROOT/usr/lib/$lib.so"
		done
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/nl-list-caches" >/dev/null
	]],
		opts
	)
	return true
end
