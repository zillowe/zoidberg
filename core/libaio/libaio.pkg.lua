local version = ZOI.VERSION or "0.3.113"
local sha512 =
	"9544f595fe325a37df2afd6369ce348005202db47363587cad29d46522304dc7e733a4cd195d9c5b724a2d4f225834b10a30307efdd1b2df245dfe2f7c18a9a2"
-- Upstream publishes no signature; this is Codeberg's archive of the
-- libaio-0.3.113 tag, as Arch Linux uses it, pinned by hash. The hash
-- matches Arch Linux's PKGBUILD (sha512).

metadata({
	name = "libaio",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The Linux-native asynchronous I/O facility (aio) library",
	website = "https://codeberg.org/jmoyer/libaio",
	git = "https://codeberg.org/jmoyer/libaio",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jeff Moyer",
		website = "https://codeberg.org/jmoyer/libaio",
	},
	provides = { "libaio.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libaio.so.1" },
		hints = { dnf = "libaio", pacman = "libaio" },
	},
	tags = { "c", "library", "async-io" },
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
	-- The archive unpacks to libaio/.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://codeberg.org/jmoyer/libaio/archive/libaio-$VER.tar.gz" \
			-o "libaio-$VER.tar.gz"
		echo "$SHA512  libaio-$VER.tar.gz" | sha512sum -c -
		tar -xf "libaio-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux, without LTO, which libaio does not support
	-- (https://codeberg.org/jmoyer/libaio/issues/10). Arch Linux's test
	-- harness run (make partcheck) is left out: it submits real AIO
	-- requests, which build sandboxes may refuse.
	cmd(
		[[
		CFLAGS="$(printf '%s' "${CFLAGS:-}" | sed 's/-flto[^ ]*//g')"
		export CFLAGS
		make -C libaio
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C libaio DESTDIR="$ROOT" install
		install -Dm644 libaio/ChangeLog libaio/README.md -t "$ROOT/usr/share/doc/libaio/"
		install -Dm644 libaio/man/*.3 -t "$ROOT/usr/share/man/man3/"
	]],
		opts
	)

	zlicense("libaio/COPYING")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/include/libaio.h"
		test -e "$ROOT/usr/lib/libaio.so.1"
	]],
		opts
	)
	return true
end
