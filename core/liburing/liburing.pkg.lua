local version = ZOI.VERSION or "2.15"
local sha512 = "8f2de8b294b14ef2802fe1806ae62a0a4e1f8a52c423e1069a97600a742492eecb1078c435624b9a094a07ae5f706a68e333714c00c904f3d93ca8acf40f81ae"
-- Upstream publishes no release tarball; this is GitHub's archive of the
-- liburing-2.15 tag, pinned by hash (it matches Gentoo's Manifest). Arch
-- Linux builds the PGP-signed git tag instead (Jens Axboe,
-- C0FC392DCADE26D975FA5E4AF7D358FB2971E0A6); an archive carries no
-- signature, so the tag's signature was checked with Sequoia and its tree
-- compared identical to this archive when the hash was pinned.

metadata({
	name = "liburing",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Linux-native io_uring I/O access library",
	website = "https://github.com/axboe/liburing",
	git = "https://github.com/axboe/liburing",
	license = "(GPL-2.0-only WITH Linux-syscall-note OR MIT) AND LGPL-2.0-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jens Axboe",
		website = "https://github.com/axboe/liburing",
	},
	provides = { "liburing.so", "liburing-ffi.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "liburing-ffi.so.2", "liburing.so.2" },
		hints = { dnf = "liburing", pacman = "liburing" },
	},
	tags = { "c", "library", "io-uring", "async-io" },
})

-- As Arch Linux, no runtime dependencies: on x86_64 liburing is built
-- without libc (its own nolibc syscall layer).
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
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/axboe/liburing/archive/refs/tags/liburing-$VER.tar.gz" \
			-o "liburing-$VER.tar.gz"
		echo "$SHA512  liburing-$VER.tar.gz" | sha512sum -c -
		tar -xf "liburing-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "liburing-liburing-$VER"
		./configure \
			--prefix=/usr \
			--mandir=/usr/share/man
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "liburing-liburing-$VER" DESTDIR="$ROOT" install
	]],
		opts
	)

	local src = "liburing-liburing-" .. version
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.GPL")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/liburing.so"
		test -e "$ROOT/usr/lib/liburing-ffi.so"
		test -e "$ROOT/usr/include/liburing.h"
	]],
		opts
	)
	return true
end
