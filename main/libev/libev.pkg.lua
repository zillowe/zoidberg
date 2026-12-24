local version = ZOI.VERSION or "4.33"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball, from its archive directory (Attic, where
-- every release is kept; the release directory itself did not answer);
-- the hash matches Arch Linux's and Alpine Linux's sha512sums and Fedora's
-- sources file. Upstream signs with signify, which Zoi does not verify, so
-- it is pinned by hash.
local sha512 =
	"c662a65360115e0b2598e3e8824cf7b33360c43a96ac9233f6b6ea2873a10102551773cad0e89e738541e75af9fd4f3e3c11cd2f251c5703aa24f193128b896b"

-- libev, a full-featured, high-performance event loop (epoll, io_uring,
-- inotify, signalfd, eventfd, timers), as Arch Linux builds it, with
-- upstream's checks and its manual page. As Arch Linux and Fedora, the
-- libevent compatibility header event.h is not installed: it would clash
-- with libevent's (@core/libevent).

metadata({
	name = "libev",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A full-featured and high-performance event loop",
	website = "https://software.schmorp.de/pkg/libev.html",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marc Alexander Lehmann",
		website = "https://software.schmorp.de/pkg/libev.html",
	},
	provides = { "libev.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libev.so.4" },
		hints = { dnf = "libev", pacman = "libev", apt = "libev4" },
	},
	tags = { "c", "library", "event-loop", "async" },
	sources = {
		{
			url = "https://dist.schmorp.de/libev/Attic/libev-" .. version .. ".tar.gz",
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

local src = "libev-" .. version

function build()
	autotools.configure(src, {
		"--disable-static",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- Libtool archives are not shipped (as with Arch's !libtool), nor
	-- libevent's header.
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm "$ROOT/usr/include/event.h"
	]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's checks (as Arch Linux's check()), then a program built
	-- against the staged library runs a timer through the default loop.
	autotools.check(src)
	sh.run([[
		test -f "$ROOT/usr/include/ev.h"
		test ! -e "$ROOT/usr/include/event.h"
		test -f "$ROOT/usr/share/man/man3/ev.3"
		w="$(mktemp -d "$PWD/libev-test.XXXXXX")"
		cat > "$w/t.c" <<'EOF'
#include <ev.h>
static int fired;
static void cb(struct ev_loop *loop, ev_timer *w, int revents)
{
	(void)w;
	(void)revents;
	fired = 1;
	ev_break(loop, EVBREAK_ALL);
}
int main(void)
{
	struct ev_loop *loop = EV_DEFAULT;
	ev_timer t;
	if (ev_version_major() != EV_VERSION_MAJOR)
		return 1;
	ev_timer_init(&t, cb, 0.01, 0.);
	ev_timer_start(loop, &t);
	ev_run(loop, 0);
	return fired ? 0 : 2;
}
EOF
		cc -I"$ROOT/usr/include" "$w/t.c" -L"$ROOT/usr/lib" -lev -o "$w/t"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		rm -rf "$w"
	]])
	return true
end
