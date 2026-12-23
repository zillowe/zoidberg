local version = ZOI.VERSION or "3.1.9"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Release signing key (Tom Tromey), as Arch Linux lists it.
local signing_key = "E9FE8AE950CB07F5BEB2E805036A75309D33E5B5"
-- Matches Arch Linux's sha512sums and Fedora's sources file.
local sha512 =
	"d8e154e9a5d62c77807e4e5d36c0faed5ce2964291be5f8b83e2968a6de52229503689a4ca2109a717ae2632a14b63ec937ca0430c91684c72063f6bc0294195"

-- As Arch Linux: GNU Source-highlight, the source-to-highlighted-document
-- converter and its library (GDB highlights source listings with it,
-- AsciiDoc's source filter calls it), on Boost.Regex. Arch's GCC 11 patch
-- (upstream commit 904949c9, no `throw` specifications) is applied, and
-- src-hilite-lesspipe.sh calls lesspipe.sh as Arch's does. Exuberant/
-- Universal Ctags, which --gen-references runs and some tests use, is not
-- packaged: those tests are skipped by upstream when it is absent.
-- Split as Fedora: main has the programs, the library and the language
-- definitions, dev the headers, .so link and pkg-config file.

metadata({
	name = "source-highlight",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Convert source code to syntax highlighted document",
	website = "https://www.gnu.org/software/src-highlite/",
	git = "https://git.savannah.gnu.org/git/src-highlite.git",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lorenzo Bettini and the GNU Source-highlight contributors",
		website = "https://www.gnu.org/software/src-highlite/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "check-regexp", "source-highlight", "source-highlight-settings", "src-hilite-lesspipe.sh" },
		dev = {},
	},
	sub_provides = {
		main = { "libsource-highlight.so" },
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
			commands = { "source-highlight" },
			libs = { "libsource-highlight.so.4" },
			hints = { dnf = "source-highlight", pacman = "source-highlight", apt = "source-highlight" },
		},
		dev = {
			hints = { dnf = "source-highlight-devel", pacman = "source-highlight", apt = "libsource-highlight-dev" },
		},
	},
	tags = { "c++", "cli", "library", "syntax-highlighting", "documentation" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/src-highlite/source-highlight-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/src-highlite/source-highlight-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/boost:dev",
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
					"zoi:@main/boost",
				},
			},
			dev = {
				required = {
					"zoi:@core/source-highlight",
					"zoi:@main/boost:dev",
				},
			},
		},
	},
})

local src = "source-highlight-" .. version

function prepare()
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/source-highlight-gcc11.patch"
		patch -Np1 -i "$PKGLUADIR/patches/source-highlight-test-gcc16.patch"
		sed -i 's/lesspipe/lesspipe.sh/' src/src-hilite-lesspipe.sh.in
	]],
		{ SRC = src }
	)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			-- The code predates C++20, GCC 16's default (std::ranges clashes).
			"CXX=g++ -std=gnu++17",
			"--sysconfdir=/etc",
			"--disable-static",
			"--with-bash-completion=/usr/share/bash-completion/completions",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- As Arch Linux, installed with the staged prefix (the bash completion
	-- directory is not under DESTDIR's control); no libtool archives.
	sh.run(
		[[
		make -C "$SRC" prefix="$ROOT/usr" \
			bash_completiondir="$ROOT/usr/share/bash-completion/completions" install
	]],
		{ SRC = src }
	)
	files.remove({ "usr/lib/*.la" })
	-- The HTML manual and examples stay in main, as in Fedora's package.
	if sub == "main" then
		files.remove({ "usr/include", "usr/lib/libsource-highlight.so", "usr/lib/pkgconfig" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libsource-highlight.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -k -C "$SRC" check
			t="$(mktemp -d)"
			printf 'int main(void) { return 0; }\n' > "$t/p.c"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/source-highlight" \
				--data-dir="$ROOT/usr/share/source-highlight" -s c -f html -i "$t/p.c" -o "$t/p.html"
			grep 'return' "$t/p.html" | grep -qi '0000ff'
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/source-highlight" --version | grep -q "$VER"
			test -f "$ROOT/usr/share/bash-completion/completions/source-highlight"
			rm -r "$t"
		]],
		dev = [[
			test -f "$ROOT/usr/include/srchilite/sourcehighlight.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" source-highlight
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
