local version = ZOI.VERSION or "4.8.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v4.8.1 tag (Arch Linux builds the same tag from
-- git); the hash matches Fedora's sources file and Gentoo's Manifest
-- (sha512). Upstream signs nothing.
local sha512 =
	"6e2eca579b43e2536bfd766ddfdc3757dfe87a834f0c3d2b52f1a4ef5250891bfd4ab29a6cff62a171a07265ef064e77b4ae5eb1b9027975e8ef8b794281ee8a"

-- libtsm, the terminal-emulator state machine (VT100 to xterm escape
-- sequences, screen and scroll-back, Unicode widths) that kmscon
-- (@main/kmscon) draws, as Arch Linux builds it, with xkbcommon's keysym
-- header and upstream's unit tests (check).
-- Split into main (the library) and dev (headers, .so link, pkg-config
-- file; Arch keeps them in the one package).

metadata({
	name = "libtsm",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Terminal-emulator state machine",
	website = "https://github.com/kmscon/libtsm",
	git = "https://github.com/kmscon/libtsm",
	license = "MIT AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Herrmann and the kmscon contributors",
		website = "https://github.com/kmscon/libtsm",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libtsm.so" },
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
			libs = { "libtsm.so.4" },
			hints = { dnf = "libtsm", pacman = "libtsm", apt = "libtsm4" },
		},
	},
	tags = { "c", "library", "terminal" },
	sources = {
		{
			url = "https://github.com/kmscon/libtsm/archive/v" .. version .. ".tar.gz",
			name = "libtsm-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the unit tests
					"zoi:@core/check",
					"zoi:@core/gcc",
					"zoi:@core/libxkbcommon",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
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
					"zoi:@main/libtsm",
				},
			},
		},
	},
})

local src = "libtsm-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libtsm.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end
	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSE_htable")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's unit tests, then a screen driven through the staged
		-- library (built against the source tree's header, which is in
		-- dev): text placed by a cursor sequence lands in its cell.
		meson.test("build")
		sh.run(
			[[
			test -e "$ROOT/usr/lib/libtsm.so.4"
			cat > tsm-test.c <<'C'
#include <libtsm.h>
#include <string.h>
static void w(struct tsm_vte *v, const char *u8, size_t len, void *data) {}
static int found;
static int cell(struct tsm_screen *s, uint64_t id, const uint32_t *ch, size_t len,
	unsigned int width, unsigned int x, unsigned int y,
	const struct tsm_screen_attr *attr, tsm_age_t age, void *data)
{
	if (y == 1 && x == 2 && len == 1 && ch[0] == 'Z')
		found = 1;
	return 0;
}
int main(void)
{
	struct tsm_screen *s;
	struct tsm_vte *v;
	if (tsm_screen_new(&s, NULL, NULL) || tsm_screen_resize(s, 80, 24))
		return 2;
	if (tsm_vte_new(&v, s, w, NULL, NULL, NULL))
		return 3;
	const char *in = "\033[2;3HZoi";
	tsm_vte_input(v, in, strlen(in));
	tsm_screen_draw(s, cell, NULL);
	return found ? 0 : 4;
}
C
			gcc -I"$SRC/src/tsm" tsm-test.c "$ROOT/usr/lib/libtsm.so.4" -o tsm-test
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./tsm-test
		]],
			{ SRC = src }
		)
	else
		sh.run(
			[[
			test -f "$ROOT/usr/include/libtsm.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libtsm)" = "$VER"
		]],
			{ VER = version }
		)
	end
	return true
end
