local version = ZOI.VERSION or "1.20.7.r38.ge82d1a6"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local commit = "e82d1a653ca94aa4ed12441424da6ce780b1e530"
local sha512 =
	"d291041ddadf92d2078ef5e9a2a3cd30cfb95b5880cc034632c68ae10231edcdb039de767cb8886fd7e27cec5715bc10d1311e68b9cc4ecf654dd46670f5d298"
-- Upstream has not released since 1.20.7 (2012). As Arch Linux, this builds
-- the later git commit above; the source is GitHub's archive of it, pinned
-- by hash (its files were checked against the commit).

-- As Arch Linux builds it. Upstream has no test suite (Arch runs none);
-- Rocky Linux 10 does not ship gpm.

metadata({
	name = "gpm",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A mouse server for the console and xterm",
	website = "https://www.nico.schottelius.org/software/gpm/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alessandro Rubini, Nico Schottelius and the gpm contributors",
		website = "https://github.com/telmich/gpm",
	},
	bins = {
		"gpm",
		"disable-paste",
		"display-buttons",
		"display-coords",
		"get-versions",
		"gpm-root",
		"hltest",
		"mev",
		"mouse-test",
	},
	provides = { "libgpm.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgpm.so.2" },
		hints = { dnf = "gpm-libs", pacman = "gpm" },
	},
	tags = { "c", "daemon", "mouse", "console" },
	sources = {
		{
			url = "https://github.com/telmich/gpm/archive/" .. commit .. ".tar.gz",
			name = "gpm-" .. commit .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autoconf, automake, libtool and texinfo for autogen.sh
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/texinfo",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
			-- pidof, used by /etc/profile.d/gpm.sh
			"zoi:@core/procps-ng",
		},
	},
})

local src = "gpm-" .. commit

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && ./autogen.sh]], { SRC = src })
	end)
end

function build()
	-- Arch Linux's options, with gnu17 (the code predates C23, GCC 15's
	-- default). Built serially: the makefiles' dependencies are incomplete.
	sh.run(
		[[
		cd "$SRC"
		export CFLAGS="${CFLAGS:-} -std=gnu17"
		./configure --prefix=/usr --sysconfdir=/etc --sbindir=/usr/bin
		make -j1
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		make -j1 DESTDIR="$ROOT" install
		rm -f "$ROOT/usr/share/info/dir"
		install -Dm644 "$PKGLUADIR/files/gpm.sh" "$ROOT/etc/profile.d/gpm.sh"
		install -Dm644 "$PKGLUADIR/files/gpm.path" "$ROOT/usr/lib/systemd/system/gpm.path"
		install -Dm644 "$PKGLUADIR/files/gpm.service" "$ROOT/usr/lib/systemd/system/gpm.service"

		# As Arch Linux: the development link and executable library.
		cd "$ROOT/usr/lib"
		ln -s libgpm.so.2.* libgpm.so
		chmod 0755 "$ROOT"/usr/lib/libgpm.so.*
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- The daemon needs a console and a mouse; here, the staged daemon
	-- runs, its tools are there, and a client program links against the
	-- staged library (without a console Gpm_Open fails cleanly, -1 or -2).
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/gpm" -v
		for t in disable-paste display-buttons display-coords get-versions gpm-root mev hltest mouse-test; do
			test -x "$ROOT/usr/bin/$t"
		done
		w="$(mktemp -d "$PWD/gpm-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <gpm.h>
int main(void)
{
	Gpm_Connect c = { GPM_DOWN, ~GPM_DOWN, 0, 0 };
	int fd = Gpm_Open(&c, 0);
	printf("%d\n", fd);
	if (fd >= 0)
		Gpm_Close();
	return 0;
}
C
		gcc -I"$ROOT/usr/include" t.c -o t -L"$ROOT/usr/lib" -lgpm
		./t < /dev/null > out 2>/dev/null || true
		test -s out
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
