local version = ZOI.VERSION or "0.83"
local sha512 = "4cf7f65fb0595158c2719d0b53b6059877f53e701fb708f4e5315f81af0d70a6083799bf1d11f33fede24edbccb78694ea5b598b286dcc60d9fb695261339879"

metadata({
	name = "ell",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Embedded Linux library",
	website = "https://git.kernel.org/pub/scm/libs/ell/ell.git/",
	git = "https://git.kernel.org/pub/scm/libs/ell/ell.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation and the ell contributors",
		website = "https://git.kernel.org/pub/scm/libs/ell/ell.git/",
	},
	provides = { "libell.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libell.so.0" },
		hints = { dnf = "ell", pacman = "ell" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "linux", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					-- The test suite's D-Bus tests start a private dbus-daemon.
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/procps-ng",
					"zoi:@core/tar",
					"zoi:@core/xz",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- The pinned sha512 vouches for the tarball: upstream's signing key is
	-- bound with SHA-1, which Zoi's OpenPGP policy rejects.
	local tarball = "ell-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://cdn.kernel.org/pub/linux/libs/ell" \
				"https://www.kernel.org/pub/linux/libs/ell" \
				"https://mirrors.kernel.org/pub/linux/libs/ell"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "ell-$VER.tar.xz"
		echo "$SHA512  ell-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	cmd([[tar -xf "ell-$VER.tar.xz"]], opts)
end

function build()
	-- As Arch Linux's PKGBUILD, with its check() (unit tests).
	cmd(
		[[
		cd "ell-$VER"
		./configure \
			--prefix=/usr \
			--disable-static
		make
		# unit/test-hwdb reads the host's /etc/udev/hwdb.bin, which the
		# build sandbox lacks; every other unit test runs.
		tests=$(printf 'print-tests:\n\t@echo $(TESTS)\n' |
			make -s -f Makefile -f - print-tests |
			tr ' ' '\n' | grep -vx 'unit/test-hwdb' | tr '\n' ' ')
		make check TESTS="$tests"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "ell-$VER" DESTDIR="$ROOT" install
		# Libtool archives are not shipped (as with Arch's !libtool).
		find "$ROOT/usr/lib" -name '*.la' -delete
	]],
		opts
	)

	zlicense("ell-" .. version .. "/COPYING")
	zdoc("ell-" .. version .. "/ChangeLog")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libell.so.0"
		test -e "$ROOT/usr/lib/libell.so"
		test -f "$ROOT/usr/include/ell/ell.h"
		test -f "$ROOT/usr/lib/pkgconfig/ell.pc"
		nm -D --defined-only "$ROOT/usr/lib/libell.so.0" | grep -qw l_main_init
	]],
		opts
	)
	return true
end
