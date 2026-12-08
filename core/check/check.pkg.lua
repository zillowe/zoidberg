local version = ZOI.VERSION or "0.15.2"
local sha512 = "cf81ca63142f33779df2e3542e049b9034d30bc502a663a4379bbfe85c7ee8fd80ce382583e781651d99fe830895122dab5b6793f87425b571c3927f0ba3b60e"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Gentoo's Manifest.

metadata({
	name = "check",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A unit testing framework for C",
	website = "https://libcheck.github.io/check/",
	git = "https://github.com/libcheck/check",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Check developers",
		website = "https://github.com/libcheck/check",
	},
	bins = { "checkmk" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libcheck.so.0" },
		hints = { dnf = "check", pacman = "check" },
	},
	provides = { "libcheck.so" },
	tags = { "c", "library", "testing" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/curl",
					"zoi:@core/gawk",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/texinfo",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gawk",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "check-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://github.com/libcheck/check/archive/$VER.tar.gz" -o "check-$VER.tar.gz"
		echo "$SHA512  check-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd(
		[[
		tar -xf "check-$VER.tar.gz"
		# Arch Linux's patches, from patches/.
		patch -d "$TOP" -Np1 -i "$PKGLUADIR/patches/0001-fix-texinfo-errors-and-warnings.patch"
		(cd "$TOP" && autoreconf -fvi)
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		# As Arch Linux's autotools build, without the Doxygen API reference.
		./configure --prefix=/usr --disable-timeout-tests --disable-static
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		make DESTDIR="$ROOT" install
		rm -f "$ROOT"/usr/lib/*.la "$ROOT/usr/share/info/dir"
	]],
		opts
	)
	zlicense("check-" .. version .. "/COPYING.LESSER")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libcheck.so" && test -f "$ROOT/usr/include/check.h"
	]],
		opts
	)
	return true
end
