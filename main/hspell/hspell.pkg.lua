local version = ZOI.VERSION or "1.4"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, fetched from Debian's mirror over HTTPS
-- (upstream serves it over plain HTTP only; Debian's orig tarball is the
-- same file, its .dsc lists the same SHA256). The hash matches Fedora's
-- sources file (SHA512) and Arch Linux's PKGBUILD, FreeBSD's distinfo and
-- Debian's .dsc (SHA256). Upstream signs it with Nadav Har'El's key, which
-- Arch Linux lists, but that key is DSA-1024 with SHA-1 bindings, which
-- Zoi does not accept: the hashes stand in.
local sha512 =
	"d0c9205d9f6a7e9e2577b685418120542235d290ee8d95e2066694c45b4083e3ce1abc38c910714cde0941fa6b211522a8259b0d880a71c5b9c5a6d77a115f1a"
local sha256 = "7310f5d58740d21d6d215c1179658602ef7da97a816bc1497c8764be97aabea3"

-- The Hebrew spell checker, as Arch Linux builds it (its hspell pkgbase):
-- the shared library with the linguistic information and the full verb
-- set (--enable-linginfo --enable-fatverb), the hspell and multispell
-- tools, the dictionary, and the Hebrew Hunspell dictionary generated from
-- it (Arch's hunspell-he). Enchant (@main/enchant) and Sonnet
-- (@main/kde/sonnet) load it. Arch Linux also converts the Hunspell
-- dictionary to Qt WebEngine's format, with qwebengine_convert_dict; that
-- needs Qt WebEngine at build time for one file, so it is left out (Qt
-- WebEngine applications read Hunspell dictionaries through their own
-- conversion). Split:
--   main:       the library, tools, dictionary and manual pages
--   dev:        the headers and the .so link
--   hunspell-he: the he_IL Hunspell dictionary (Arch's hunspell-he)

metadata({
	name = "hspell",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Hebrew spell-checker",
	website = "http://hspell.ivrix.org.il/",
	license = "AGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Nadav Har'El and Dan Kenigsberg",
		website = "http://hspell.ivrix.org.il/",
	},
	sub_packages = { "main", "dev", "hunspell-he" },
	main_subs = { "main" },
	sub_bins = {
		main = { "hspell", "hspell-i", "multispell" },
		dev = {},
		["hunspell-he"] = {},
	},
	sub_provides = {
		main = { "libhspell.so" },
		dev = {},
		["hunspell-he"] = {},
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
			libs = { "libhspell.so.0" },
			commands = { "hspell" },
			hints = { dnf = "hspell", pacman = "hspell", apt = "hspell" },
		},
		["hunspell-he"] = {
			hints = { dnf = "hunspell-he", pacman = "hunspell-he", apt = "hunspell-he" },
		},
	},
	tags = { "c", "library", "spell-checker", "hebrew", "i18n" },
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/h/hspell/hspell_" .. version .. ".orig.tar.gz",
			name = "hspell-" .. version .. ".tar.gz",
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
					"zoi:@core/gawk",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/zlib",
					"zoi:@main/hunspell",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/perl",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/hspell",
				},
			},
			["hunspell-he"] = {},
		},
	},
	test = {
		required = {
			"zoi:@core/glibc:locales",
		},
	},
})

local src = "hspell-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libhspell.so",
}
local hunspell_files = {
	"usr/share/hunspell",
	"usr/share/myspell",
}

function build()
	once.run("built", function()
		-- As Arch Linux: the Perl scripts load the tree's own modules, and
		-- the build runs serially (its generated files race otherwise).
		sh.run(
			[[
			cd "$SRC"
			export PERLLIB="$PWD"
			./configure --prefix=/usr --mandir=/usr/share/man \
				--enable-linginfo --enable-fatverb --enable-shared
			make
			make hunspell
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		rm -f "$ROOT/usr/lib/libhspell.a"
		# Arch Linux's hunspell-he: the he_IL dictionary, with the myspell
		# links.
		install -Dm644 "$SRC/he.dic" "$ROOT/usr/share/hunspell/he_IL.dic"
		install -Dm644 "$SRC/he.aff" "$ROOT/usr/share/hunspell/he_IL.aff"
		install -d "$ROOT/usr/share/myspell/dicts"
		ln -s /usr/share/hunspell/he_IL.dic "$ROOT/usr/share/myspell/dicts/he_IL.dic"
		ln -s /usr/share/hunspell/he_IL.aff "$ROOT/usr/share/myspell/dicts/he_IL.aff"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
		files.remove(hunspell_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "hunspell-he" then
		files.keep(hunspell_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library against the staged dictionary (the hspell
		-- tool only reads the installed one): a correct word passes, a
		-- misspelt one does not. The library takes ISO-8859-8.
		main = [[
			test -e "$ROOT/usr/lib/libhspell.so.0"
			test -f "$ROOT/usr/share/hspell/hebrew.wgz"
			readelf -d "$ROOT/usr/bin/hspell" | grep -q 'libhspell\.so\.0'
			cat > hspell-check.c <<-'EOF'
			#include <stdio.h>
			#include <hspell.h>
			int main(int argc, char **argv) {
				struct dict_radix *dict;
				int preflen;
				if (argc != 3) return 2;
				hspell_set_dictionary_path(argv[1]);
				if (hspell_init(&dict, 0) != 0) return 2;
				return hspell_check_word(dict, argv[2], &preflen) ? 0 : 1;
			}
			EOF
			gcc -I"$SRC" -o hspell-check hspell-check.c "$ROOT/usr/lib/libhspell.so.0"
			dict="$ROOT/usr/share/hspell/hebrew.wgz"
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./hspell-check "$dict" "$(printf 'שלום' | iconv -f UTF-8 -t ISO-8859-8)"
			! LD_LIBRARY_PATH="$ROOT/usr/lib" ./hspell-check "$dict" "$(printf 'שלוםםםם' | iconv -f UTF-8 -t ISO-8859-8)"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/hspell.h"
			test -f "$ROOT/usr/include/linginfo.h"
			test -L "$ROOT/usr/lib/libhspell.so"
		]],
		["hunspell-he"] = [[
			test -s "$ROOT/usr/share/hunspell/he_IL.dic"
			test -s "$ROOT/usr/share/hunspell/he_IL.aff"
			test -L "$ROOT/usr/share/myspell/dicts/he_IL.dic"
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
