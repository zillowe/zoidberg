local version = ZOI.VERSION or "8.3.6"
-- Version is <release>.<patchlevel>: the release tarball plus the official
-- upstream patches readline83-001 .. readline83-<patchlevel>, committed in
-- readline-8.3-patches/ (each checked against its upstream .sig with gpg and
-- against Gentoo's Manifest when added).
local basever = string.match(version, "^(%d+%.%d+)")
local patchlevel = string.match(version, "^%d+%.%d+%.(%d+)$") or "0"
local sha512 = "513002753dcf5db9213dbbb61d51217245f6a40d33b1dd45238e8062dfa8eef0c890b87a5548e11db959e842724fb572c4d3d7fb433773762a63c30efe808344"
-- Upstream signs releases and patches (key 7C0135FB088AAF6C66C650B9BB5869F064EA74AB,
-- Chet Ramey), but the key is only bound with SHA-1 self-signatures, which
-- Zoi's verifier rejects. The signatures were checked with gpg when this hash
-- and the patches were recorded; the pinned hash is the trust anchor.

metadata({
	name = "readline",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "GNU readline library",
	website = "https://tiswww.case.edu/php/chet/readline/rltop.html",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Chet Ramey",
		website = "https://tiswww.case.edu/php/chet/readline/rltop.html",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libhistory.so.8", "libreadline.so.8" },
		hints = { dnf = "readline", pacman = "readline" },
	},
	backup = {
		"${usrroot}/etc/inputrc",
	},
	tags = { "c", "library", "line-editing" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/readline/readline-" .. basever .. ".tar.gz",
				"https://ftp.gnu.org/gnu/readline/readline-" .. basever .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/readline/readline-" .. basever .. ".tar.gz",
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
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { BASEVER = basever, PLEVEL = patchlevel } }

function prepare()
	cmd(
		[[
		cd "readline-$BASEVER"
		flat=$(echo "$BASEVER" | tr -d '.')
		p=1
		while [ "$p" -le "$PLEVEL" ]; do
			patch -p0 -i "$PKGLUADIR/patches/readline$flat-$(printf '%03d' "$p")"
			p=$((p + 1))
		done

		# Remove RPATH from shared objects
		sed -i 's|-Wl,-rpath,$(libdir) ||g' support/shobj-conf
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "readline-$BASEVER"

		CFLAGS="${CFLAGS} -fPIC"
		./configure --prefix=/usr
		make -j"$(nproc)" SHLIB_LIBS=-lncurses
	]],
		opts
	)
end

function package()
	cmd(
		[[
		mkdir -p "$ROOT/etc"

		make -C "readline-$BASEVER" DESTDIR="$ROOT" install
		install -m644 "$PKGLUADIR/files/inputrc" "$ROOT/etc/inputrc"
	]],
		opts
	)

	zlicense("readline-" .. basever .. "/COPYING")
end

function test()
	-- A program built against the staged headers and library: the library's
	-- version, and lines added to the history and read back (the history
	-- API needs no terminal).
	cmd(
		[[
		test -e "$ROOT/usr/lib/libreadline.so"
		test -e "$ROOT/usr/lib/libhistory.so"
		w="$(mktemp -d "$PWD/readline-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <stdio.h>
#include <string.h>
#include <readline/readline.h>
#include <readline/history.h>
int main(int argc, char **argv)
{
	if (strcmp(rl_library_version, argv[1]))
		return 1;
	using_history();
	add_history("zoi");
	add_history("berg");
	HIST_ENTRY *h = history_get(history_base + 1);
	if (!h || strcmp(h->line, "berg") || history_length != 2)
		return 2;
	return 0;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -lreadline
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t" "$BASEVER"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
