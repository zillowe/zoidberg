local version = ZOI.VERSION or "0.15.7"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"d5c0496fc2cd74c7fdf1b4ccbcd72012436bfbcb87ba167de42a9a8080ec0c01ee9c4f03948b13c6400b32fd3c4e3aaf62d6c35f7f223e7e0eb180608baf54d8"
-- Release signing key (Mathieu Desnoyers), as listed by Arch Linux. The
-- copy committed here is the current one from keys.openpgp.org: Arch
-- Linux's copy carries only the 2021 self-signature, whose expiry (2023)
-- predates this release's signature.
local signing_key = "2A0B4ED915F2D3FA45F5B16217280A9781186ACF"

-- As Arch Linux builds it. Arch runs no tests; test() runs upstream's
-- `make check` (unit tests and the short regression tests).

metadata({
	name = "liburcu",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = "https://lttng.org/files/urcu/userspace-rcu-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".asc",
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

local src = "userspace-rcu-" .. version

function build()
	autotools.configure(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/LICENSE.md")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/MIT.txt")
	zlicense(src .. "/LICENSES/LicenseRef-Boehm-GC.txt")
	zlicense(src .. "/LICENSES/CC-BY-4.0.txt")
end

function test()
	-- Upstream's unit tests and short regression tests (every flavour's
	-- read-side and grace-period primitives, the lock-free data structures);
	-- then the staged headers and libraries.
	autotools.check(src)
	sh.run([[
		test -f "$ROOT/usr/include/urcu.h"
		test -e "$ROOT/usr/lib/liburcu.so.8"
		test -e "$ROOT/usr/lib/liburcu-cds.so.8"
		test -f "$ROOT/usr/lib/pkgconfig/liburcu.pc"
	]])
	return true
end
