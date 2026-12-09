local version = ZOI.VERSION or "1.18.3"
local sha512 =
	"2fc3ea3ab905f027ad48c2bc9e3f4f3953a8849d6be1ee2ac94ccc777138484fc6f10ff075b6b0cedc3a17fd012b217a339790aef2bef9c8cb1f27026e0b223a"
-- Upstream publishes no release tarball, only tags (libdnet-<version>);
-- the GitHub archive of the tag ships a generated configure. Gentoo and
-- Alpine Linux publish no sha512 for this version, so the hash was computed
-- from the downloaded file (its sha256 matches Arch Linux's PKGBUILD).

metadata({
	name = "libdnet",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simplified, portable interface to several low-level networking routines",
	website = "https://github.com/ofalk/libdnet",
	git = "https://github.com/ofalk/libdnet",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dug Song, Oliver Falk and the libdnet contributors",
		website = "https://github.com/ofalk/libdnet",
	},
	bins = {
		"dnet",
		"dnet-config",
	},
	provides = { "libdnet.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libdnet.so.1" },
		hints = { dnf = "libdnet", pacman = "libdnet" },
		private = true,
	},
	tags = { "c", "library", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }
local srcdir = "libdnet-libdnet-" .. version

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/ofalk/libdnet/archive/libdnet-$VER.tar.gz" \
			-o "libdnet-$VER.tar.gz"
		echo "$SHA512  libdnet-$VER.tar.gz" | sha512sum -c -
		tar -xf "libdnet-$VER.tar.gz"
		cd "libdnet-libdnet-$VER"
		# As Gentoo: dnet-config should not add -L/usr/lib to the flags of
		# programs that link against the library.
		sed -i -e 's|-L$libdir ||g' dnet-config.in
	]],
		opts
	)
end

function build()
	-- Options as Arch Linux (which regenerates configure from the git tag;
	-- the archive ships it). The Python module is not built, and the check
	-- suite is not compiled: it needs privileges and network interfaces a
	-- build container lacks (Arch Linux skips it for that reason).
	cmd(
		[[
		cd "libdnet-libdnet-$VER"
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--without-python \
			--disable-check \
			--disable-static
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "libdnet-libdnet-$VER" DESTDIR="$ROOT" install
		# Libtool archives are not shipped (as with Arch's !libtool).
		find "$ROOT/usr/lib" -name '*.la' -delete
	]],
		opts
	)
	zlicense(srcdir .. "/LICENSE")
	zdoc(srcdir .. "/README.md")
	zdoc(srcdir .. "/THANKS")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libdnet.so"
		test -e "$ROOT/usr/lib/libdnet.so.1"
		test -f "$ROOT/usr/include/dnet.h"
		test "$("$ROOT/usr/bin/dnet-config" --version)" = "$VER"
		# Parse an address into its bytes, using the staged library.
		bytes="$(LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/dnet" addr 192.0.2.1 | od -An -tu1 | tr -s ' ')"
		test "$bytes" = " 192 0 2 1"
	]],
		opts
	)
	return true
end
