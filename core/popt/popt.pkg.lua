local version = ZOI.VERSION or "1.19"
local sha512 = "5d1b6a15337e4cd5991817c1957f97fc4ed98659870017c08f26f754e34add31d639d55ee77ca31f29bb631c0b53368c1893bd96cf76422d257f7997a11f6466"
-- Upstream publishes release tarballs without signatures; the hash below
-- matches the one Arch Linux pins for the same tarball.

metadata({
	name = "popt",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Command line option parsing library",
	website = "https://github.com/rpm-software-management/popt",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The RPM Project",
		website = "https://rpm.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpopt.so.0" },
		hints = { dnf = "popt", pacman = "popt" },
	},
	tags = { "c", "library", "cli-parser" },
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
	local tarball = "popt-" .. version .. ".tar.gz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://ftp.osuosl.org/pub/rpm/popt/releases/popt-1.x"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "popt-$VER.tar.gz"
		echo "$SHA512  popt-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd([[tar -xf "popt-$VER.tar.gz"]], opts)
end

function build()
	cmd(
		[[
		cd "popt-$VER"
		./configure --prefix=/usr --disable-static
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "popt-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("popt-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libpopt.so.0"
		test -e "$ROOT/usr/lib/libpopt.so"
		test -f "$ROOT/usr/include/popt.h"
		test -f "$ROOT/usr/lib/pkgconfig/popt.pc"
		nm -D --defined-only "$ROOT/usr/lib/libpopt.so.0" | grep -qw poptGetContext
	]],
		opts
	)
	return true
end
