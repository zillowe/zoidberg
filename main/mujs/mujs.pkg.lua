local version = ZOI.VERSION or "1.3.11"
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's PKGBUILD
-- (sha256). Upstream does not sign it.
local sha256 = "456a395769daf110a30f9bf6f793044261e261481d5dca33b63cdc8714774ca4"

-- MuJS, Artifex's embeddable JavaScript interpreter (mpv runs its
-- JavaScript scripts with it), built as Arch Linux builds it: the release
-- build with readline, installed as the shared library (libmujs.so, which
-- upstream does not version), its header and pkg-config file and the mujs
-- interpreter, with Arch's patch making the Makefile use the
-- distribution's flags (patches/, matching its sha256sums) and the HTML
-- documentation. Upstream ships no test suite.

metadata({
	name = "mujs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Embeddable JavaScript interpreter in C",
	website = "https://mujs.com/",
	git = "https://codeberg.org/ccxvii/mujs",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Artifex Software, Inc.",
		website = "https://artifex.com/",
	},
	bins = { "mujs" },
	-- It has no soname, so what links with it (mpv) loads it by its path.
	provides = { "libmujs.so", "so:/usr/lib/libmujs.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	-- On other systems the host's own package stands in for this one
	-- (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmujs.so" },
		hints = { dnf = "mujs", pacman = "mujs", apt = "libmujs3" },
	},
	tags = { "c", "library", "javascript", "interpreter" },
	sources = {
		{
			url = "https://mujs.com/downloads/mujs-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/readline",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/readline",
		},
	},
})

local src = "mujs-" .. version

function prepare()
	sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/010-mujs-use-arch-flags.patch"]], { SRC = src })
end

function build()
	sh.run([[make -C "$SRC" prefix=/usr release]], { SRC = src })
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" prefix=/usr install-shared
		install -dm755 "$ROOT/usr/share/doc"
		cp -dr --no-preserve=ownership "$SRC/docs" "$ROOT/usr/share/doc/mujs"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged interpreter and library: a script run by mujs, and a
	-- program linked against libmujs that evaluates JavaScript.
	sh.run(
		[=[
		T="$(mktemp -d "$PWD/mujs-test.XXXXXX")"
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		printf 'print([1, 2, 3].map(function (x) { return x * 14; }).join(","));\n' > "$T/a.js"
		test "$("$ROOT/usr/bin/mujs" "$T/a.js")" = "14,28,42"
		cat > "$T/t.c" <<'EOF'
#include <stdio.h>
#include <mujs.h>
int main(void) {
	js_State *J = js_newstate(NULL, NULL, 0);
	js_dostring(J, "var zoi = 'zoid' + 'berg';");
	js_getglobal(J, "zoi");
	printf("%s\n", js_tostring(J, -1));
	js_freestate(J);
	return 0;
}
EOF
		cc -I"$ROOT/usr/include" "$T/t.c" -L"$ROOT/usr/lib" -lmujs -o "$T/t"
		test "$("$T/t")" = zoidberg
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" mujs
		rm -rf "$T"
	]=],
		{}
	)
	return true
end
