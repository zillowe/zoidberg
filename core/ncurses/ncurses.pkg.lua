local version = ZOI.VERSION or "6.6"
local sha512 = "02647baae53abc844fbadee5b0a2187ad073125c4e8950df6d1c4feb781cb74ba64fb838cedfee2c246c39932187f6775b1df124f18b99a4233f0d98c72191de"
-- Release signing key (Thomas E. Dickey), as published on invisible-island.net.
local signing_key = "19882D92DDA4C400C22C0D56CC2AF4472167BE03"

metadata({
	name = "ncurses",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "System V Release 4.0 curses emulation library",
	website = "https://invisible-island.net/ncurses/ncurses.html",
	license = "MIT-open-group",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas E. Dickey",
		website = "https://invisible-island.net/ncurses/ncurses.html",
	},
	bins = {
		"clear",
		"infocmp",
		"ncursesw6-config",
		"reset",
		"tabs",
		"tic",
		"toe",
		"tput",
		"tset",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = {
			"libformw.so.6",
			"libmenuw.so.6",
			"libncurses++w.so.6",
			"libncursesw.so.6",
			"libpanelw.so.6",
			"libtic.so.6",
			"libtinfo.so.6",
		},
		hints = { dnf = "ncurses-libs ncurses-c++-libs", pacman = "ncurses" },
	},
	tags = { "c", "library", "terminal", "tui" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/ncurses/ncurses-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/ncurses/ncurses-" .. version .. ".tar.gz",
				"https://invisible-mirror.net/archives/ncurses/ncurses-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf-archive",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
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
		cd "ncurses-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/ncurses-6.6-libs.patch"
		patch -Np1 -i "$PKGLUADIR/patches/ncurses-6.6-pkgconfig.patch"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "ncurses-$VER"

		./configure \
			--prefix=/usr \
			--disable-root-access \
			--disable-root-environ \
			--disable-setuid-environ \
			--enable-widec \
			--enable-pc-files \
			--mandir=/usr/share/man \
			--with-cxx-binding \
			--with-cxx-shared \
			--with-manpage-format=normal \
			--with-pkg-config-libdir=/usr/lib/pkgconfig \
			--with-shared \
			--with-versioned-syms \
			--with-xterm-kbs=del \
			--without-ada

		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		mkdir -p "$ROOT"/usr/lib/pkgconfig

		make DESTDIR="$ROOT" install -C "ncurses-$VER"

		# Non-wide-character compatibility wrappers
		for lib in ncurses ncurses++ form panel menu; do
			printf "INPUT(-l%sw)\n" "${lib}" > "$ROOT/usr/lib/lib${lib}.so"
			ln -sf "${lib}w.pc" "$ROOT/usr/lib/pkgconfig/${lib}.pc"
		done

		# Curses compatibility
		printf "INPUT(-lncursesw)\n" > "$ROOT/usr/lib/libcursesw.so"
		ln -sf libncurses.so "$ROOT/usr/lib/libcurses.so"

		# Tic and tinfo compatibility
		_major="${VER%%.*}"
		for lib in tic tinfo; do
			printf "INPUT(libncursesw.so.%s)\n" "${_major}" > "$ROOT/usr/lib/lib${lib}.so"
			ln -sf "libncursesw.so.${_major}" "$ROOT/usr/lib/lib${lib}.so.${_major}"
			ln -sf ncursesw.pc "$ROOT/usr/lib/pkgconfig/${lib}.pc"
		done
	]],
		opts
	)

	zlicense("ncurses-" .. version .. "/COPYING")
end

function test()
	-- The staged terminfo database and tools: xterm's entry has the
	-- backspace key Arch Linux configures (kbs=DEL), tic compiles an entry
	-- into a database of its own and infocmp reads it back, the pkg-config
	-- file carries no build-time linker flags (Arch's patch), and a
	-- program built against the staged libncursesw (through the libtinfo
	-- compatibility link script) looks up capabilities of xterm. That one is
	-- read from the build root's own database: run by root, as builds are,
	-- the library ignores TERMINFO (--disable-root-environ).
	cmd(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		B="$ROOT/usr/bin"
		"$B/tic" -V | grep -qF "ncurses $VER"
		test -f "$ROOT/usr/share/terminfo/x/xterm"
		"$B/infocmp" -A "$ROOT/usr/share/terminfo" -1 xterm | grep -qF 'kbs=^?,'
		w="$(mktemp -d "$PWD/ncurses-test.XXXXXX")"
		printf 'zoiterm|Zoidberg test terminal,\n\tcols#80, lines#24,\n\tclear=\\E[H\\E[2J, bel=^G,\n' > "$w/zoi.ti"
		"$B/tic" -x -o "$w/terminfo" "$w/zoi.ti"
		"$B/infocmp" -A "$w/terminfo" -1 zoiterm | grep -qF 'cols#80,'
		if grep -q -- '-Wl,' "$ROOT/usr/lib/pkgconfig/ncursesw.pc"; then
			echo "build-time linker flags in ncursesw.pc" >&2
			exit 1
		fi
		cat > "$w/t.c" <<'C'
#include <string.h>
#include <curses.h>
#include <term.h>
int main(void)
{
	int err;
	if (setupterm("xterm", 1, &err) != OK)
		return 1;
	const char *clear = tigetstr("clear");
	if (clear == NULL || clear == (char *)-1 || strncmp(clear, "\033[H\033[2J", 7))
		return 2;
	return tigetnum("cols") == 80 ? 0 : 3;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -ltinfo
		"$w/t"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
