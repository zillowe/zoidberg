local version = ZOI.VERSION or "0.60.8.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNU's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag, so it lists no
-- signing key: the tarball is pinned by hash.
local sha512 =
	"708aaec8c177ae05b72bbe64d74f4bcb1834eb07ad4ca5912918dfa017f99eba3ae95b29837df6df1f71d547a7f02acc3dd253ca2a93aa068b13e1fc542e2ec8"

-- As Arch Linux builds it (shared, with translations and the info manuals,
-- linked --as-needed, /usr/lib/aspell pointing at the data directory).
-- Dictionaries are separate (aspell-<lang>); Sonnet's Aspell backend
-- (@main/kde/sonnet) builds against this. Upstream's tarball has no test
-- suite, so the staged programs are run instead.
--   main: libaspell, libpspell, the programs, filters, character sets and
--         manuals
--   dev:  headers, .so links, the pkg-config file and pspell-config

metadata({
	name = "aspell",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A spell checker designed to eventually replace Ispell",
	website = "http://aspell.net/",
	git = "https://github.com/GNUAspell/aspell",
	license = "LGPL-2.0-or-later AND LGPL-2.1-only AND GPL-2.0-or-later AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kevin Atkinson and the GNU Aspell contributors",
		website = "http://aspell.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "aspell", "aspell-import", "precat", "preunzip", "prezip", "prezip-bin", "run-with-aspell", "word-list-compress" },
		dev = { "pspell-config" },
	},
	sub_provides = {
		main = { "libaspell.so", "libpspell.so" },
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
			libs = { "libaspell.so.15" },
			hints = { dnf = "aspell", pacman = "aspell", apt = "libaspell15" },
		},
	},
	tags = { "spelling", "library", "cli" },
	sources = {
		{
			url = "https://ftp.gnu.org/gnu/aspell/aspell-" .. version .. ".tar.gz",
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
					"zoi:@core/gettext",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/ncurses",
				},
				optional = {
					"zoi:@core/perl: aspell-import, to import old dictionaries",
				},
			},
			dev = {
				required = {
					"zoi:@main/aspell",
				},
			},
		},
	},
})

local src = "aspell-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libaspell.so",
	"usr/lib/libpspell.so",
	"usr/lib/pkgconfig",
	"usr/bin/pspell-config",
	"usr/share/info/aspell-dev.info*",
	"usr/share/man/man1/pspell-config.1*",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--sysconfdir=/etc" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		rm -f "$ROOT"/usr/lib/*.la "$ROOT"/usr/lib/aspell-0.60/*.la "$ROOT"/usr/share/info/dir
		ln -s aspell-0.60 "$ROOT"/usr/lib/aspell
	]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/modules/speller/default/affix.license")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged aspell runs, and a word list goes through prezip's
		-- compressor and back unchanged.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libaspell.so.15"
			test -e "$ROOT/usr/lib/libpspell.so.15"
			test -L "$ROOT/usr/lib/aspell"
			test -f "$ROOT/usr/lib/aspell-0.60/iso-8859-1.cset"
			ls "$ROOT"/usr/lib/aspell-0.60/*-filter.so >/dev/null
			"$ROOT/usr/bin/aspell" --version | grep -q "$VER"
			printf 'alpha\nalphabet\nbeta\n' > words.txt
			"$ROOT/usr/bin/word-list-compress" c < words.txt | "$ROOT/usr/bin/word-list-compress" d | cmp - words.txt
			rm -f words.txt
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/aspell.h"
			test -f "$ROOT/usr/include/pspell/pspell.h"
			test -L "$ROOT/usr/lib/libaspell.so"
			test "$(sh "$ROOT/usr/bin/pspell-config" --version)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
