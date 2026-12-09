local version = ZOI.VERSION or "1.9"
local sha512 = "30e58bd448ee71a792aa6999b4d3ae50ed510be86ecc0a05ae8e9e75bef51b0cfad0335099524a22ac9adc90d5b7c8c34d646f483d3cd5f2026e870d3147ef5f"
-- Upstream publishes unsigned release tarballs, over plain HTTP only (the
-- site's TLS certificate does not cover libndp.org); the tarball is pinned
-- by hash, which matches Gentoo's Manifest (sha512).

metadata({
	name = "libndp",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for Neighbor Discovery Protocol",
	website = "http://libndp.org/",
	git = "https://github.com/jpirko/libndp",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jiri Pirko",
		website = "https://github.com/jpirko/libndp",
	},
	bins = { "ndptool" },
	provides = { "libndp.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libndp.so.0" },
		hints = { dnf = "libndp", pacman = "libndp" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "ipv6", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/tar",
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
	-- The release tarball (Arch Linux builds the git tag and so runs
	-- autogen.sh; the tarball ships its configure).
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"http://libndp.org/files/libndp-$VER.tar.gz" \
			-o "libndp-$VER.tar.gz"
		echo "$SHA512  libndp-$VER.tar.gz" | sha512sum -c -
		tar -xf "libndp-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD, with its check().
	cmd(
		[[
		cd "libndp-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--localstatedir=/var \
			--libexecdir=/usr/lib \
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
		make -C "libndp-$VER" DESTDIR="$ROOT" install
		# Libtool archives are not shipped (as with Arch's !libtool).
		find "$ROOT/usr/lib" -name '*.la' -delete
	]],
		opts
	)

	zlicense("libndp-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libndp.so.0"
		test -f "$ROOT/usr/include/ndp.h"
		test -f "$ROOT/usr/lib/pkgconfig/libndp.pc"
		if command -v nm >/dev/null; then
			nm -D --defined-only "$ROOT/usr/lib/libndp.so.0" | grep -qw ndp_open
		fi
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/ndptool" --help >ndptool-help.txt 2>&1 || true
		grep -qF "Available commands" ndptool-help.txt
		rm ndptool-help.txt
	]],
		opts
	)
	return true
end
