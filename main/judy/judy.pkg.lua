local version = ZOI.VERSION or "1.0.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's last release (SourceForge); the hash is Arch Linux's
-- sha512sums. Upstream signs nothing.
local sha512 =
	"1a0d59b092c80d95270a3089cd25ee0ddad1d591101b03784e2e46dfc73bce445a7fb495b449043544a366c09b35b833556053bf3bf65dd00abbd786d26c6980"

-- Judy, a C library of sparse dynamic arrays (Judy1, JudyL, JudySL,
-- JudyHS), as Arch Linux builds it: Arch Linux's patch (patches/0001,
-- the same file as its judy-fix-source-date.patch) drops the build date
-- from the generated manual pages, then the build system is regenerated
-- and built serially, as Arch Linux does. MariaDB's OQGraph engine
-- (@main/mariadb) uses it. Upstream's tests run in test(), as Arch Linux
-- runs them.
--   main: libJudy
--   dev:  Judy.h, the .so link and the manual pages (the API reference)

metadata({
	name = "judy",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library creating and accessing dynamic arrays",
	website = "https://judy.sourceforge.net/",
	git = "https://sourceforge.net/projects/judy/",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Doug Baskins and Hewlett-Packard",
		website = "https://judy.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libJudy.so" },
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
			libs = { "libJudy.so.1" },
			hints = { dnf = "Judy", pacman = "judy" },
		},
	},
	tags = { "c", "library", "data-structures" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/judy/Judy-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/c5/Judy-" .. version .. ".tar.gz",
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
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
					"zoi:@main/judy",
				},
			},
		},
	},
})

local src = "judy-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libJudy.so",
	"usr/share/man",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		-- Serially, as Arch Linux builds it (the generated tables race).
		-- The manual pages go to a directory that is empty in the tarball,
		-- which the source bundle does not keep.
		sh.run([[mkdir -p "$SRC/doc/man/man3" && make -C "$SRC" -j1]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	-- automake takes a page's section from its suffix, and these have none
	-- until they are installed: JudyL ends up as JudyL.JudyL.
	sh.run([[
		cd "$ROOT/usr/share/man/man3"
		for page in *; do
			case "$page" in
				*.3) ;;
				*) mv "$page" "${page%.*}.3" ;;
			esac
		done
	]])
	files.remove({ "usr/lib/libJudy.la" })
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
		-- Upstream's tests, then a JudyL array, built against the source's
		-- header, runs on the staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libJudy.so.1"
			test ! -e "$ROOT/usr/lib/libJudy.so"
			w="$(mktemp -d "$PWD/judy-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <Judy.h>
int main(void)
{
	Pvoid_t a = (Pvoid_t) NULL;
	PWord_t v;
	Word_t i, bytes;
	for (i = 1; i <= 1000; i++) {
		JLI(v, a, i * 7);
		*v = i;
	}
	JLG(v, a, 700);
	if (v == NULL || *v != 100)
		return 1;
	JLFA(bytes, a);
	return bytes > 0 ? 0 : 1;
}
EOF
			gcc "$w/t.c" -o "$w/t" -I"$SRC/src" "$ROOT/usr/lib/libJudy.so.1"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/Judy.h"
			test -L "$ROOT/usr/lib/libJudy.so"
			ls "$ROOT"/usr/share/man/man3/JudyL.3* >/dev/null
			ls "$ROOT"/usr/share/man/man3/JLI.3* >/dev/null
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
