local version = ZOI.VERSION or "2.10"
local sha512 =
	"a3dae5e4a6b93b1f5bf7435e8ab114a9be57252e9efc5dd444947d7a2d031b0819f34bcaeb35f60b5629a01b1238d738735a64db8f672be9690d3c80094511a4"
-- Upstream publishes no signature; the release tarball, as Arch Linux uses
-- it, is pinned by hash. The hash matches Gentoo's Manifest and Fedora's
-- sources (sha512).

metadata({
	name = "lzo",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable lossless data compression library",
	website = "https://www.oberhumer.com/opensource/lzo",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Markus F.X.J. Oberhumer",
		website = "https://www.oberhumer.com",
	},
	provides = { "liblzo2.so", "libminilzo.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "liblzo2.so.2", "libminilzo.so.0" },
		hints = { dnf = "lzo lzo-minilzo", pacman = "lzo" },
	},
	tags = { "c", "library", "compression" },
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
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://www.oberhumer.com/opensource/lzo/download/lzo-$VER.tar.gz" \
			-o "lzo-$VER.tar.gz"
		echo "$SHA512  lzo-$VER.tar.gz" | sha512sum -c -
		tar -xf "lzo-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux: the shared library, plus a shared build of minilzo.
	cmd(
		[[
		cd "lzo-$VER"
		./configure --prefix=/usr --enable-shared
		make

		gcc ${CPPFLAGS:-} ${CFLAGS:-} -fpic -Iinclude/lzo -o minilzo/minilzo.o -c minilzo/minilzo.c
		gcc ${LDFLAGS:-} -shared -o libminilzo.so.0 -Wl,-soname,libminilzo.so.0 minilzo/minilzo.o

		make test
		make check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "lzo-$VER"
		make DESTDIR="$ROOT" install

		install -m755 libminilzo.so.0 "$ROOT/usr/lib"
		install -p -m644 minilzo/minilzo.h "$ROOT/usr/include/lzo"
		ln -s libminilzo.so.0 "$ROOT/usr/lib/libminilzo.so"
	]],
		opts
	)

	zlicense("lzo-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/include/lzo/lzo1x.h"
		test -e "$ROOT/usr/lib/liblzo2.so.2"
		test -e "$ROOT/usr/lib/libminilzo.so.0"
	]],
		opts
	)
	return true
end
