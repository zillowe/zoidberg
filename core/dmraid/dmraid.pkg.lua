-- Arch Linux's version 1.0.0.rc16.3 is upstream's release 1.0.0.rc16-3.
local version = ZOI.VERSION or "1.0.0.rc16.3"
local sh = REQUIRE("sh")
local upstream_ver = string.gsub(version, "%.(%d+)$", "-%1")
local sha512 =
	"7c45e5117adc52fc2094b1b2bad4f4c518a46317a2196611966d72085ba3587c4ac8d1080f9d934888c01788f2b2d3d621c6f0d3e2a023c0fb1f9f3fa7fc127e"
-- Upstream publishes no signature; the release tarball, as Arch Linux uses
-- it, is pinned by hash. The hash matches Gentoo's Manifest (sha512).

-- As Arch Linux builds it: its patch, mkinitcpio hook, tmpfiles entry and
-- systemd unit (files/ and patches/, matching Arch's sha256sums). Upstream
-- has no test suite. Rocky Linux 10 no longer ships dmraid.

metadata({
	name = "dmraid",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Device mapper RAID interface",
	website = "https://people.redhat.com/~heinzm/sw/dmraid/",
	-- The top-level LICENSE says "version 2 of the License, or (at your
	-- option) any later version" (Arch Linux lists GPL-2.0-only).
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Heinz Mauelshagen",
		website = "https://people.redhat.com/~heinzm/sw/dmraid/",
	},
	bins = { "dmraid", "dmevent_tool" },
	provides = { "libdmraid.so", "libdmraid-events-isw.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libdmraid.so.1" },
		hints = { pacman = "dmraid" },
	},
	tags = { "c", "cli", "storage", "raid" },
	sources = {
		{
			url = "https://people.redhat.com/~heinzm/sw/dmraid/src/dmraid-" .. upstream_ver .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/lvm2:device-mapper",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local src = "dmraid/" .. upstream_ver .. "/dmraid"

function prepare()
	-- The tarball unpacks to dmraid/<version>/dmraid. Arch Linux's patch:
	-- constant format strings for syslog().
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/dmraid-format-security.patch"
		autoreconf -fvi
	]],
		{ SRC = src }
	)
end

function build()
	-- Arch Linux's options, as gnu17 (the 2010 sources predate C23), built
	-- serially (the Makefiles' dependencies are incomplete).
	sh.run(
		[[
		cd "$SRC"
		export CFLAGS="${CFLAGS:-} -std=gnu17"
		./configure --enable-led --enable-intel_led
		make -j1
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		make DESTDIR="$ROOT" sbindir=/usr/bin prefix=/usr libdir=/usr/lib \
			mandir=/usr/share/man includedir=/usr/include install

		files="$PKGLUADIR/files"
		install -Dm644 "$files/dmraid_install" "$ROOT/usr/lib/initcpio/install/dmraid"
		install -Dm644 "$files/dmraid_hook" "$ROOT/usr/lib/initcpio/hooks/dmraid"
		install -Dm644 "$files/dmraid_tmpfiles" "$ROOT/usr/lib/tmpfiles.d/dmraid.conf"
		install -Dm644 "$files/dmraid.service" "$ROOT/usr/lib/systemd/system/dmraid.service"

		# As Arch Linux: the headers and static library are installed
		# executable.
		chmod 644 "$ROOT"/usr/include/dmraid/* "$ROOT/usr/lib/libdmraid.a"
	]],
		{ SRC = src }
	)

	-- Arch Linux's dmraid.install only prints a notice for upgrades from
	-- releases before 1.0.0.rc15, which never existed in Zoidberg.
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/LICENSE_GPL")
	zlicense(src .. "/LICENSE_LGPL")
end

function test()
	-- dmraid asks the kernel's device mapper for its version even for
	-- --version, which a build sandbox may not have: the staged files, and
	-- that the program links (its libraries resolve).
	sh.run([[
		test -x "$ROOT/usr/bin/dmraid"
		test -f "$ROOT/usr/include/dmraid/dmraid.h"
		test -f "$ROOT/usr/share/man/man8/dmraid.8"
		test -f "$ROOT/usr/lib/systemd/system/dmraid.service"
		LD_LIBRARY_PATH="$ROOT/usr/lib" ldd "$ROOT/usr/bin/dmraid" > dmraid.ldd
		if grep -q 'not found' dmraid.ldd; then cat dmraid.ldd >&2; exit 1; fi
	]])
	return true
end
