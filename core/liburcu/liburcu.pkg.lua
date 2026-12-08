local version = ZOI.VERSION or "0.15.7"
local sha512 =
	"d5c0496fc2cd74c7fdf1b4ccbcd72012436bfbcb87ba167de42a9a8080ec0c01ee9c4f03948b13c6400b32fd3c4e3aaf62d6c35f7f223e7e0eb180608baf54d8"
-- Release signing key (Mathieu Desnoyers), as listed by Arch Linux. The
-- copy committed here is the current one from keys.openpgp.org: Arch
-- Linux's copy carries only the 2021 self-signature, whose expiry (2023)
-- predates this release's signature.
local signing_key = "2A0B4ED915F2D3FA45F5B16217280A9781186ACF"

metadata({
	name = "liburcu",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "LGPLv2.1 userspace RCU (read-copy-update) library",
	website = "https://lttng.org/urcu",
	git = "https://github.com/urcu/userspace-rcu",
	-- The libraries are LGPL-2.1-or-later; some installed headers are MIT
	-- or Boehm-GC (from atomic_ops) and the installed documentation is
	-- CC-BY-4.0 (Arch Linux lists LGPL-2.1).
	license = "LGPL-2.1-or-later AND MIT AND LicenseRef-Boehm-GC AND CC-BY-4.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mathieu Desnoyers",
		website = "https://lttng.org/urcu",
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
			"liburcu-bp.so.8",
			"liburcu-cds.so.8",
			"liburcu-common.so.8",
			"liburcu-mb.so.8",
			"liburcu-memb.so.8",
			"liburcu-qsbr.so.8",
			"liburcu.so.8",
		},
		hints = { dnf = "userspace-rcu", pacman = "liburcu" },
	},
	tags = { "c", "library", "concurrency", "rcu" },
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
	local tarball = "userspace-rcu-" .. version .. ".tar.bz2"
	cmd(
		[[
		base="https://lttng.org/files/urcu"
		curl -sSfL --retry 3 --retry-all-errors "$base/userspace-rcu-$VER.tar.bz2" -o "userspace-rcu-$VER.tar.bz2"
		curl -sSfL --retry 3 --retry-all-errors "$base/userspace-rcu-$VER.tar.bz2.asc" -o "userspace-rcu-$VER.tar.bz2.asc"
		echo "$SHA512  userspace-rcu-$VER.tar.bz2" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "userspace-rcu-$VER.tar.bz2"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "userspace-rcu-$VER"
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd([[make -C "userspace-rcu-$VER" DESTDIR="$ROOT" install]], opts)

	local src = "userspace-rcu-" .. version
	zlicense(src .. "/LICENSE.md")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/MIT.txt")
	zlicense(src .. "/LICENSES/LicenseRef-Boehm-GC.txt")
	zlicense(src .. "/LICENSES/CC-BY-4.0.txt")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/include/urcu.h"
		test -e "$ROOT/usr/lib/liburcu.so.8"
		test -e "$ROOT/usr/lib/liburcu-cds.so.8"
	]],
		opts
	)
	return true
end
