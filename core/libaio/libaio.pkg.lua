local version = ZOI.VERSION or "0.3.113"
local sh = REQUIRE("sh")
local sha512 =
	"9544f595fe325a37df2afd6369ce348005202db47363587cad29d46522304dc7e733a4cd195d9c5b724a2d4f225834b10a30307efdd1b2df245dfe2f7c18a9a2"
-- Upstream publishes no signature; this is Codeberg's archive of the
-- libaio-0.3.113 tag, as Arch Linux uses it, pinned by hash. The hash
-- matches Arch Linux's PKGBUILD (sha512).

metadata({
	name = "libaio",
	repo = "core",
	version = version,
	revision = "2",
	-- No link-time optimisation, as Arch Linux (options=(!lto)).
	build_flags = {
		cflags = { remove = { "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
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
	sources = {
		-- The archive unpacks to libaio/.
		{
			url = "https://codeberg.org/jmoyer/libaio/archive/libaio-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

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
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

function build()
	-- As Arch Linux, without LTO, which libaio does not support
	-- (https://codeberg.org/jmoyer/libaio/issues/10).
	sh.run([[
		CFLAGS="$(printf '%s' "${CFLAGS:-}" | sed 's/-flto[^ ]*//g')"
		export CFLAGS
		make -C libaio
	]])
end

function package()
	sh.run([[
		make -C libaio DESTDIR="$ROOT" install
		install -Dm644 libaio/ChangeLog libaio/README.md -t "$ROOT/usr/share/doc/libaio/"
		install -Dm644 libaio/man/*.3 -t "$ROOT/usr/share/man/man3/"
	]])
	zlicense("libaio/COPYING")
end

function test()
	-- Arch Linux's harness (make partcheck) submits AIO to many files and
	-- devices, which build sandboxes may refuse in part. Here a program
	-- built against the staged library reads a file through one AIO
	-- request; where the sandbox refuses io_setup (ENOSYS or EPERM) it says
	-- so and only the linking is checked.
	sh.run([[
		w="$(mktemp -d "$PWD/libaio-test.XXXXXX")"
		cd "$w"
		printf 'zoi aio\n' > data
		cat > t.c <<'C'
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <libaio.h>
int main(void)
{
	io_context_t ctx = 0;
	int r = io_setup(1, &ctx);
	if (r == -ENOSYS || r == -EPERM) {
		puts("io_setup refused by the sandbox");
		return 0;
	}
	if (r < 0)
		return 1;
	char buf[16] = { 0 };
	int fd = open("data", O_RDONLY);
	struct iocb cb, *cbs[1] = { &cb };
	io_prep_pread(&cb, fd, buf, 8, 0);
	if (io_submit(ctx, 1, cbs) != 1)
		return 2;
	struct io_event ev;
	if (io_getevents(ctx, 1, 1, &ev, NULL) != 1 || ev.res != 8)
		return 3;
	io_destroy(ctx);
	return strcmp(buf, "zoi aio\n") == 0 ? 0 : 4;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -laio
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
