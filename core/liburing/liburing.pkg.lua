local version = ZOI.VERSION or "2.15"
local sh = REQUIRE("sh")
local sha512 =
	"8f2de8b294b14ef2802fe1806ae62a0a4e1f8a52c423e1069a97600a742492eecb1078c435624b9a094a07ae5f706a68e333714c00c904f3d93ca8acf40f81ae"
-- Upstream publishes no release tarball; this is GitHub's archive of the
-- liburing-2.15 tag, pinned by hash (it matches Gentoo's Manifest). Arch
-- Linux builds the PGP-signed git tag instead (Jens Axboe,
-- C0FC392DCADE26D975FA5E4AF7D358FB2971E0A6); an archive carries no
-- signature, so the tag's signature was checked with Sequoia and its tree
-- compared identical to this archive when the hash was pinned.

-- As Arch Linux builds it. Upstream's tests drive io_uring, which container
-- seccomp profiles commonly block (Arch runs none); test() submits one
-- request where the sandbox allows it.

metadata({
	name = "liburing",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = "https://github.com/axboe/liburing/archive/refs/tags/liburing-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

-- As Arch Linux, no runtime dependencies: on x86_64 liburing is built
-- without libc (its own nolibc syscall layer).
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
})

local src = "liburing-liburing-" .. version

function build()
	-- Arch Linux's options (liburing's own configure script).
	sh.run(
		[[
		cd "$SRC"
		./configure --prefix=/usr --mandir=/usr/share/man
		make -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.GPL")
end

function test()
	-- A program built against the staged library submits a no-op and reaps
	-- its completion; where the sandbox refuses io_uring (EPERM or ENOSYS)
	-- it says so and only the linking is checked.
	sh.run([[
		test -e "$ROOT/usr/lib/liburing-ffi.so"
		test -f "$ROOT/usr/lib/pkgconfig/liburing.pc"
		w="$(mktemp -d "$PWD/liburing-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <errno.h>
#include <stdio.h>
#include <liburing.h>
int main(void)
{
	struct io_uring ring;
	int r = io_uring_queue_init(4, &ring, 0);
	if (r == -EPERM || r == -ENOSYS) {
		puts("io_uring refused by the sandbox");
		return 0;
	}
	if (r < 0)
		return 1;
	struct io_uring_sqe *sqe = io_uring_get_sqe(&ring);
	io_uring_prep_nop(sqe);
	sqe->user_data = 42;
	if (io_uring_submit(&ring) != 1)
		return 2;
	struct io_uring_cqe *cqe;
	if (io_uring_wait_cqe(&ring, &cqe) || cqe->user_data != 42 || cqe->res != 0)
		return 3;
	io_uring_cqe_seen(&ring, cqe);
	io_uring_queue_exit(&ring);
	return 0;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -luring
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
