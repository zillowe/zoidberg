local version = ZOI.VERSION or "1.7.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file (sha512) and Arch Linux's PKGBUILD (sha256).
-- Upstream signs nothing.
local sha512 =
	"528b5042b81f5ba89eb5797eb51c6ab4c1ad02e4e9ae0d9f2ae212d52a0da1a69d0d5d7fe2dfd239127a61505a1d36b6219f42b0cecdddd509cd9deec5c03719"
local sha256 = "9c650ace31d4d8cc1da925a9507c3de1d50f1a54857af2f72429f517d5d53467"

-- The Hunspell spell checker and morphological analyser (Enchant's main
-- provider, @main/enchant, and the spell checker of LibreOffice and the
-- browsers), as Arch Linux builds it: the library, the interactive
-- hunspell tool (ncurses, readline), the dictionary tools and manual
-- pages, with Arch Linux's generic libhunspell.so link for projects that
-- do not use pkg-config. Dictionaries are separate packages. Upstream's
-- tests run in test(), as Arch Linux's check() runs them. Split into main
-- (the library and tools) and dev (headers, .so links, pkg-config file).

metadata({
	name = "hunspell",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Spell checker and morphological analyzer library and program",
	website = "https://hunspell.github.io/",
	git = "https://github.com/hunspell/hunspell",
	license = "LGPL-2.1-or-later OR GPL-2.0-or-later OR MPL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "László Németh and the Hunspell contributors",
		website = "https://hunspell.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "hunspell", "hunzip", "hzip", "analyze", "chmorph", "munch", "unmunch", "affixcompress", "makealias", "wordforms", "wordlist2hunspell", "ispellaff2myspell" },
		dev = {},
	},
	sub_provides = {
		main = { "libhunspell-1.7.so" },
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
			libs = { "libhunspell-1.7.so.0" },
			commands = { "hunspell" },
			hints = { dnf = "hunspell", pacman = "hunspell", apt = "hunspell" },
		},
	},
	tags = { "c++", "library", "spell-checker", "i18n" },
	sources = {
		{
			url = "https://github.com/hunspell/hunspell/releases/download/v" .. version .. "/hunspell-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/gettext",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/ncurses",
					"zoi:@core/readline",
				},
				optional = {
					"zoi:@core/perl:for ispellaff2myspell",
				},
			},
			dev = {
				required = {
					"zoi:@main/hunspell",
				},
			},
		},
	},
})

local src = "hunspell-" .. version
local series = version:match("^(%d+%.%d+)")
local dev_files = {
	"usr/include",
	"usr/lib/libhunspell-" .. series .. ".so",
	"usr/lib/libhunspell.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--with-ui", "--with-readline" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	-- As Arch Linux: a generic link for projects not using pkg-config.
	sh.run([[ln -s "libhunspell-$SERIES.so" "$ROOT/usr/lib/libhunspell.so"]], { SERIES = series })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
	zlicense(src .. "/COPYING.MPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then a word checked
		-- against a small dictionary with the staged tool.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			printf 'SET UTF-8\n' > zoi.aff
			printf '2\nhello\nworld\n' > zoi.dic
			test "$(echo 'hello wrold' | "$ROOT/usr/bin/hunspell" -d ./zoi -l)" = wrold
			"$ROOT/usr/bin/hunspell" -v | grep -F "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/hunspell/hunspell.hxx"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion hunspell)" = "$VER"
			test -e "$ROOT/usr/lib/libhunspell.so"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
