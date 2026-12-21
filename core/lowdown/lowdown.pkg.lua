local version = ZOI.VERSION or "3.2.1"
local tag = "VERSION_" .. version:gsub("%.", "_")
local sha512 = "73c7e614fc9cc5a4c441f95e9fc3b078db5456eeee5ad42212111d7837c9fe482cf34ae116e1a62eef5afc56bf98640a1f1656044c4b13aec3fe7e3622e44c87"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.

metadata({
	name = "lowdown",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A simple markdown translator",
	website = "https://kristaps.bsd.lv/lowdown/",
	git = "https://github.com/kristapsdz/lowdown",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kristaps Dzonsons",
		website = "https://github.com/kristapsdz/lowdown",
	},
	bins = { "lowdown", "lowdown-diff" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "liblowdown.so.5" },
		hints = { pacman = "lowdown" },
	},
	provides = { "liblowdown.so" },
	tags = { "c", "cli", "markdown" },
	sources = {
		{
			url = "https://github.com/kristapsdz/lowdown/archive/refs/tags/" .. tag .. ".tar.gz",
			name = "lowdown-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bmake",
					"zoi:@core/gcc",
					"zoi:@core/libmd",
					-- configure asks make for CC, AR and CFLAGS.
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libmd",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TAG = tag, TOP = "lowdown-" .. tag } }

function build()
	cmd(
		[[
		cd "$TOP"
		# As Arch Linux, with BSD make. configure takes CFLAGS from the
		# environment but CPPFLAGS and LDFLAGS only as arguments (Arch
		# edits LDFLAGS into Makefile.configure afterwards).
		./configure PREFIX=/usr MANDIR=/usr/share/man \
			CPPFLAGS="${CPPFLAGS:-}" LDFLAGS="${LDFLAGS:-}"
		bmake
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		bmake DESTDIR="$ROOT" install install_lib_common install_shared
		libver="$(grep "^LIBVER" Makefile | sed "s/.*= //")"
		ln -sf "liblowdown.so.$libver" "$ROOT/usr/lib/liblowdown.so"
	]],
		opts
	)
	zlicense("lowdown-" .. tag .. "/LICENSE.md")
end

function test()
	-- Upstream's regression suite (each output format against its expected
	-- file), as Arch Linux's check() runs it; then the staged lowdown and a
	-- program built against the staged library.
	cmd(
		[[
		bmake -C "$TOP" regress
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		printf '# Hi\n' | "$ROOT/usr/bin/lowdown" -Tman -s | grep -q '^\.SH'
		printf '*zoi*\n' | "$ROOT/usr/bin/lowdown" -Thtml | grep -qF '<em>zoi</em>'
		test -f "$ROOT/usr/lib/pkgconfig/lowdown.pc"
		w="$(mktemp -d "$PWD/lowdown-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <sys/queue.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <lowdown.h>
int main(void)
{
	struct lowdown_opts opts;
	char *out = NULL;
	size_t outsz = 0;
	memset(&opts, 0, sizeof(opts));
	opts.type = LOWDOWN_HTML;
	if (!lowdown_buf(&opts, "**zoi**", 7, &out, &outsz, NULL))
		return 1;
	return strstr(out, "<strong>zoi</strong>") ? 0 : 2;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -llowdown -lm
		"$w/t"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
