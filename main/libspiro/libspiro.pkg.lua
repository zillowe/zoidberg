local version = ZOI.VERSION or "20261208"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with its generated
-- configure script); the hash matches Fedora's sources file (sha512).
-- Upstream signs nothing (Arch Linux builds the git tag).
local sha512 =
	"5720dca49d3df6b6b2885d0c717b23a604d4b2828484a614a318eb0ef7d8f426d693e3fadbdac4075eabb01e280ce411eae666c9dd879bf57e12694a6f26a39f"

-- libspiro, Raph Levien's Spiro curves (clothoid splines through control
-- points) as a library, from FontForge, as Arch Linux builds it. GEGL's
-- vector stroke operations (gegl:vector-stroke, GIMP's paths) draw
-- with it. Upstream's tests (make check) run in test(), as Arch Linux's
-- check().
-- Split into main (the library and manual page) and dev (headers, .so
-- link and pkg-config file; Arch keeps them in the one package).

metadata({
	name = "libspiro",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library that simplifies the drawing of beautiful curves",
	website = "https://github.com/fontforge/libspiro",
	git = "https://github.com/fontforge/libspiro",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Raph Levien, Joe Da Silva and the FontForge contributors",
		website = "https://github.com/fontforge/libspiro",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libspiro.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libspiro.so.1" },
			hints = { dnf = "libspiro", pacman = "libspiro", apt = "libspiro1" },
		},
	},
	tags = { "c", "library", "graphics", "curves", "fonts" },
	sources = {
		{
			url = "https://github.com/fontforge/libspiro/releases/download/"
				.. version
				.. "/libspiro-dist-"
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
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libspiro",
				},
			},
		},
	},
})

local src = "libspiro-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libspiro.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--sysconfdir=/etc", "--localstatedir=/var", "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/libspiro.la]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the staged library
		-- turns four corner points into a closed Bézier outline.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libspiro.so.1"
			# The headers and the .so link are in :dev: a whole copy to build with.
			all="$PWD/all"
			make -C "$SRC" DESTDIR="$all" install >/dev/null
			cat > spiro-test.c <<'EOF'
#include <spiroentrypoints.h>
#include <stdio.h>
static int moves = 0, segs = 0;
static void mv(bezctx *b, double x, double y, int o) { moves++; }
static void ln(bezctx *b, double x, double y) { segs++; }
static void qd(bezctx *b, double a, double c, double x, double y) { segs++; }
static void cu(bezctx *b, double a, double c, double d, double e, double x, double y) { segs++; }
static void mk(bezctx *b, int k) {}
int main(void) {
	spiro_cp cp[] = { {0, 0, 'o'}, {100, 0, 'o'}, {100, 100, 'o'}, {0, 100, 'o'} };
	bezctx bc = { mv, ln, qd, cu, mk };
	int done = 0;
	SpiroCPsToBezier1(cp, 4, 1, &bc, &done);
	if (!done) return 1;
	return (moves == 1 && segs >= 4) ? 0 : 2;
}
EOF
			cc -o spiro-test spiro-test.c -I"$all/usr/include" -L"$all/usr/lib" -lspiro -lm
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./spiro-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/spiroentrypoints.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libspiro
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
