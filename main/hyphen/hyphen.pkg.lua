local version = ZOI.VERSION or "2.8.10"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (the GitHub release asset, with its configure
-- script), pinned by Fedora's sources file (sha512). Upstream publishes no
-- signature; Arch Linux builds GitHub's archive of the tag, pinned by
-- sha256.
local sha512 =
	"11f84b64c41f74b7ac716a0c6e06710ee14d3a61df9b64111e73765273541aff8739fe2fb1ae9a6331df8eb180c92c2304150aa67628a1c76482259e849b3d3f"

-- The hyphenation library of LibreOffice and WebKitGTK, built and split as
-- Arch Linux does:
--   main: libhyphen, its header and pkg-config file (Arch's hyphen leaves
--         the header in too), and substrings.pl, the pattern converter
--   en:   the English (US) hyphenation patterns, linked for the other
--         English locales and into /usr/share/myspell/dicts (Arch's
--         hyphen-en)

-- The English locales that use the en_US patterns (Arch Linux's list).
local en_aliases = {
	"en_AG",
	"en_AU",
	"en_BS",
	"en_BW",
	"en_BZ",
	"en_CA",
	"en_DK",
	"en_GB",
	"en_GH",
	"en_HK",
	"en_IE",
	"en_IN",
	"en_JM",
	"en_NA",
	"en_NZ",
	"en_PH",
	"en_SG",
	"en_TT",
	"en_ZA",
	"en_ZW",
}

metadata({
	name = "hyphen",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for high quality hyphenation and justification",
	website = "https://github.com/hunspell/hyphen",
	git = "https://github.com/hunspell/hyphen",
	license = "GPL-2.0-only OR LGPL-2.1-or-later OR MPL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "László Németh and the Hunspell developers",
		website = "https://github.com/hunspell/hyphen",
	},
	sub_packages = { "main", "en" },
	main_subs = { "main", "en" },
	sub_bins = {
		main = { "substrings.pl" },
		en = {},
	},
	sub_provides = {
		main = { "libhyphen.so" },
		en = {},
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
			libs = { "libhyphen.so.0" },
			hints = { dnf = "hyphen", pacman = "hyphen", apt = "libhyphen0" },
		},
		en = {
			hints = { dnf = "hyphen-en", pacman = "hyphen-en", apt = "hyphen-en-us" },
		},
	},
	tags = { "c", "library", "text", "hyphenation" },
	sources = {
		{
			url = "https://github.com/hunspell/hyphen/releases/download/v"
				.. version
				.. "/hyphen-"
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
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					-- substrings.pl
					"zoi:@core/perl",
				},
			},
			en = {
				optional = {
					"zoi:@main/hyphen: the library that reads these patterns",
				},
			},
		},
	},
})

local src = "hyphen-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		-- Arch Linux's install targets for hyphen: the library, the script,
		-- the header and the pkg-config file.
		autotools.install(src, {})
		files.remove({ "usr/share/hyphen" })
		sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	else
		-- The patterns (install-hyphDATA), with Arch Linux's links.
		sh.run(
			[[
			make -C "$SRC" DESTDIR="$ROOT" install-hyphDATA
			cd "$ROOT/usr/share/hyphen"
			test -f hyph_en_US.dic
			for lang in $ALIASES; do
				ln -s hyph_en_US.dic "hyph_$lang.dic"
			done
			install -dm755 "$ROOT/usr/share/myspell/dicts"
			for f in "$ROOT"/usr/share/hyphen/*; do
				ln -s "/usr/share/hyphen/${f##*/}" "$ROOT/usr/share/myspell/dicts/"
			done
		]],
			{ SRC = src, ALIASES = table.concat(en_aliases, " ") }
		)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's tests (Arch Linux runs none), then the staged library
		-- hyphenating a word with the English patterns of the build tree.
		sh.run(
			[[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libhyphen.so.0"
			test -f "$ROOT/usr/include/hyphen.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" hyphen
			echo hyphenation > hyphen-test.txt
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$SRC/.libs/example" "$SRC/hyph_en_US.dic" hyphen-test.txt |
				grep -Eq 'hy[-=]phen[-=]a'
			rm hyphen-test.txt
		]],
			{ SRC = src }
		)
	else
		sh.run([[
			test -s "$ROOT/usr/share/hyphen/hyph_en_US.dic"
			test "$(readlink "$ROOT/usr/share/hyphen/hyph_en_GB.dic")" = hyph_en_US.dic
			test -L "$ROOT/usr/share/myspell/dicts/hyph_en_US.dic"
		]])
	end
	return true
end
