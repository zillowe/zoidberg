local version = ZOI.VERSION or "1.9.1"
-- kernel.org's snapshot of the libtraceevent-<version> tag, which upstream
-- publishes no signature for. The hash matches Arch Linux's sha512sums.
local sha512 =
	"188afb541ef4d049fce7cf052a42f60ad631c1b9b85fcad7776a9a2a321f7f804590709bc118e2870d495b2b7d3e441e933d355cba36e6293689f01ac857eac2"

metadata({
	name = "libtraceevent",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to parse the Linux kernel's raw trace events",
	website = "https://www.trace-cmd.org",
	git = "https://git.kernel.org/pub/scm/libs/libtrace/libtraceevent.git",
	license = "LGPL-2.1-only AND GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steven Rostedt and the libtraceevent contributors",
		website = "https://www.trace-cmd.org",
	},
	provides = { "libtraceevent.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libtraceevent.so.1" },
		hints = { dnf = "libtraceevent", pacman = "libtraceevent", apt = "libtraceevent1" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "kernel", "tracing" },
	sources = {
		{
			url = "https://git.kernel.org/pub/scm/libs/libtrace/libtraceevent.git/snapshot/libtraceevent-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xmlto",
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
local opts = { check = true, env = { VER = version } }

function build()
	-- -j1, as Arch Linux: the plugins' build has races.
	cmd(
		[[
		cd "libtraceevent-$VER"
		make -j1 prefix=/usr libdir_relative=lib EXTRA_CFLAGS="${CFLAGS:-}"
		# Called directly, the documentation needs the build directory (obj).
		make -C Documentation obj="$PWD" prefix=/usr man
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "libtraceevent-$VER"
		make -j1 prefix=/usr libdir_relative=lib pkgconfig_dir=/usr/lib/pkgconfig \
			EXTRA_CFLAGS="${CFLAGS:-}" DESTDIR="$ROOT" install
		make -C Documentation obj="$PWD" prefix=/usr DESTDIR="$ROOT" install-man
	]],
		opts
	)
	zlicense("libtraceevent-" .. version .. "/LICENSES")
end

function test()
	cmd(
		[[
		test -L "$ROOT/usr/lib/libtraceevent.so"
		test -f "$ROOT/usr/lib/pkgconfig/libtraceevent.pc"
		# The documentation's Makefile ignores a failing xmlto.
		ls "$ROOT"/usr/share/man/man3/tep_alloc.3*
		cat > trace.c <<'C'
#include <stdio.h>
#include <traceevent/event-parse.h>
int main(void)
{
	struct tep_handle *tep = tep_alloc();

	if (!tep)
		return 1;
	tep_free(tep);
	puts("ok");
	return 0;
}
C
		gcc -I"$ROOT/usr/include" trace.c -o trace -L"$ROOT/usr/lib" -ltraceevent
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./trace
	]],
		opts
	)
	return true
end
