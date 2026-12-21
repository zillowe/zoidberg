local version = ZOI.VERSION or "2.1.4"
local sha512 = "e1d351b7f4c13825c415f3b8078abd538863614a8aa443e3c5e5b85110372084ff4385c4b17eb7a546807188265285ca4b6493b6db9670d490f7743b89f11c4f"
-- Upstream publishes no release tarball or signature; this is GitHub's
-- archive of the v2.1.4 tag, pinned by hash. The hash matches Arch Linux's
-- PKGBUILD and Gentoo's Manifest (both sha512).

metadata({
	name = "unibilium",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A terminfo parsing library",
	website = "https://github.com/neovim/unibilium",
	git = "https://github.com/neovim/unibilium",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lukas Mai and the Neovim contributors",
		website = "https://github.com/neovim/unibilium",
	},
	provides = { "libunibilium.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libunibilium.so.4" },
		hints = { dnf = "unibilium", pacman = "unibilium" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "terminfo", "terminal" },
	sources = {
		{
			url = "https://github.com/neovim/unibilium/archive/v" .. version .. ".tar.gz",
			name = "unibilium-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autoconf, automake and libtool for autoreconf
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- pod2man builds the man pages.
					"zoi:@core/perl",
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

function prepare()
	cmd(
		[[
		cd "unibilium-$VER"
		autoreconf -fi
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "unibilium-$VER"
		./configure --prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "unibilium-$VER" DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("unibilium-" .. version .. "/LICENSE")
	zlicense("unibilium-" .. version .. "/LGPLv3")
	zlicense("unibilium-" .. version .. "/GPLv3")
end

function test()
	-- A program built against the staged library makes a terminfo entry
	-- in memory, dumps it in the compiled format and reads it back.
	cmd(
		[[
		test -e "$ROOT/usr/lib/libunibilium.so"
		test -e "$ROOT/usr/include/unibilium.h"
		w="$(mktemp -d "$PWD/unibilium-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <string.h>
#include <unibilium.h>
int main(void)
{
	char buf[4096];
	unibi_term *t = unibi_dummy();
	unibi_set_name(t, "zoiterm");
	unibi_set_num(t, unibi_columns, 80);
	unibi_set_str(t, unibi_clear_screen, "\033[H\033[2J");
	size_t n = unibi_dump(t, buf, sizeof(buf));
	if (n == 0 || n > sizeof(buf))
		return 1;
	unibi_term *u = unibi_from_mem(buf, n);
	if (!u || unibi_get_num(u, unibi_columns) != 80)
		return 2;
	if (strcmp(unibi_get_str(u, unibi_clear_screen), "\033[H\033[2J"))
		return 3;
	unibi_destroy(u);
	unibi_destroy(t);
	return 0;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lunibilium
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
