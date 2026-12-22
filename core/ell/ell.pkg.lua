local version = ZOI.VERSION or "0.83"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"4cf7f65fb0595158c2719d0b53b6059877f53e701fb708f4e5315f81af0d70a6083799bf1d11f33fede24edbccb78694ea5b598b286dcc60d9fb695261339879"

-- As Arch Linux builds it, with its unit tests as Arch runs them. Rocky
-- Linux does not ship ell on its own (iwd bundles it).

metadata({
	name = "ell",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Embedded Linux library",
	website = "https://git.kernel.org/pub/scm/libs/ell/ell.git/",
	git = "https://git.kernel.org/pub/scm/libs/ell/ell.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation and the ell contributors",
		website = "https://git.kernel.org/pub/scm/libs/ell/ell.git/",
	},
	provides = { "libell.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libell.so.0" },
		hints = { dnf = "ell", pacman = "ell" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "linux", "networking" },
	sources = {
		-- The pinned sha512 vouches for the tarball: upstream's signing key is
		-- bound with SHA-1, which Zoi's OpenPGP policy rejects.
		{
			url = {
				"https://cdn.kernel.org/pub/linux/libs/ell/ell-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/linux/libs/ell/ell-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/libs/ell/ell-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The test suite's D-Bus tests start a private dbus-daemon.
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/procps-ng",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
		},
	},
})

local src = "ell-" .. version

function build()
	autotools.configure(src, { "--disable-static" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- Libtool archives are not shipped (as with Arch's !libtool).
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
	zdoc(src .. "/ChangeLog")
end

function test()
	-- Upstream's unit tests, as Arch Linux runs them, except unit/test-hwdb,
	-- which reads the host's /etc/udev/hwdb.bin (the build sandbox has
	-- none). Then a program built against the staged library runs its
	-- main loop until a timeout ends it.
	sh.run(
		[[
		cd "$SRC"
		tests=$(printf 'print-tests:\n\t@echo $(TESTS)\n' |
			make -s -f Makefile -f - print-tests |
			tr ' ' '\n' | grep -vx 'unit/test-hwdb' | tr '\n' ' ')
		make -j"$(nproc)" check TESTS="$tests"
	]],
		{ SRC = src }
	)
	sh.run([[
		w="$(mktemp -d "$PWD/ell-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <ell/ell.h>
static void done(struct l_timeout *timeout, void *data)
{
	puts("timeout");
	l_main_quit();
}
int main(void)
{
	if (!l_main_init())
		return 1;
	l_timeout_create_ms(10, done, NULL, NULL);
	int status = l_main_run();
	l_main_exit();
	return status;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lell
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./t)" = timeout
		test -f "$ROOT/usr/lib/pkgconfig/ell.pc"
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
