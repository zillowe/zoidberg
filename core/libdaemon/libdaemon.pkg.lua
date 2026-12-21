local version = ZOI.VERSION or "0.14"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, unsigned. The hash matches Arch Linux's
-- PKGBUILD and Alpine Linux's APKBUILD.
local sha512 =
	"a96b25c09bd63cc192c1c5f8b5bf34cc6ad0c32d42ac14b520add611423b6ad3d64091a47e0c7ab9a94476a5e645529abccea3ed6b23596567163fba88131ff2"

-- Needed by libteam's teamd. Built as Arch Linux builds it: the build
-- system regenerated (the tarball's is from 2009), without the lynx-based
-- README conversion and without the static library.

metadata({
	name = "libdaemon",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lightweight C library that eases the writing of UNIX daemons",
	website = "https://0pointer.de/lennart/projects/libdaemon/",
	git = "https://git.0pointer.net/libdaemon.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lennart Poettering",
		website = "https://0pointer.de/lennart/",
	},
	provides = { "libdaemon.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libdaemon.so.0" },
		hints = { dnf = "libdaemon", pacman = "libdaemon", apt = "libdaemon0" },
	},
	tags = { "c", "library", "daemon" },
	sources = {
		{
			url = "https://0pointer.de/lennart/projects/libdaemon/libdaemon-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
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

local src = "libdaemon-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
	end)
end

function build()
	autotools.configure(src, {
		"--localstatedir=/var",
		"--disable-lynx",
		"--disable-static",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -rf "$ROOT/usr/share/doc"
	]])
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README")
end

function test()
	-- No test suite upstream. A program built against the staged library
	-- writes and reads back its PID file.
	sh.run([[
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libdaemon
		w="$(mktemp -d "$PWD/libdaemon-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <unistd.h>
#include <libdaemon/dpid.h>
static const char *pidfile(void) { return "./t.pid"; }
int main(void)
{
	daemon_pid_file_proc = pidfile;
	if (daemon_pid_file_create() < 0)
		return 1;
	if (daemon_pid_file_is_running() != getpid())
		return 2;
	return daemon_pid_file_remove() < 0;
}
C
		gcc t.c -o t -I"$ROOT/usr/include" -L"$ROOT/usr/lib" -ldaemon
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
