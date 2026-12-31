local version = ZOI.VERSION or "10.2.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- asciidoc releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD.
local sha512 =
	"02d064aab8dfb05af4ae49a7c7bd1381156c6c90f95b2494218c80f01c39987cb971d68c533b5519abade77be9832b3fab653d8ae2ca7bb682c5bb720612839f"

-- As Arch Linux builds it (a wheel installed with installer, the man pages
-- made with asciidoc's own a2x), split as Rocky Linux splits asciidoc:
--   main: asciidoc and a2x, their Python package and filters, and the man
--         pages
--   docs: the user guide, FAQ, cheat sheet and examples (Rocky's
--         asciidoc-doc)
-- The filters' tools are optional: graphviz (main/graphviz, an optional
-- dependency and, as Arch Linux, a test one) and GNU Source-highlight
-- (core/source-highlight, likewise); LilyPond and dblatex are not packaged
-- yet. Rocky's latex sub-package is folded
-- into main until dblatex is. Rocky's table separator patch is upstream since 10.2.1.

metadata({
	name = "asciidoc",
	repo = "core",
	version = version,
	revision = "6",
	description = "Text document format for short documents, articles, books and UNIX man pages",
	website = "https://asciidoc.org/",
	git = "https://github.com/asciidoc-py/asciidoc-py",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The asciidoc-py authors",
		website = "https://github.com/asciidoc-py/asciidoc-py",
	},
	sub_packages = { "main", "docs" },
	-- docs was called doc before.
	sub_replaces = {
		docs = { "@core/asciidoc:doc" },
	},
	main_subs = { "main" },
	sub_bins = {
		main = { "a2x", "asciidoc" },
		docs = {},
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
			commands = { "asciidoc" },
			hints = { dnf = "asciidoc", pacman = "asciidoc", apt = "asciidoc-base" },
		},
	},
	tags = { "python", "cli", "documentation", "markup" },
	sources = {
		{
			url = "https://github.com/asciidoc-py/asciidoc-py/releases/download/"
				.. version
				.. "/asciidoc-"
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
					"zoi:@core/autoconf",
					"zoi:@core/docbook/xml",
					"zoi:@core/docbook/xsl",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/docbook/xsl",
					"zoi:@core/libxslt",
					"zoi:@core/python",
				},
				optional = {
					"zoi:@core/source-highlight:the source-highlight filter",
					"zoi:@main/graphviz:the graphviz filter",
				},
			},
			docs = {},
		},
	},
	test = {
		required = {
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-mock",
			"zoi:@core/source-highlight",
			"zoi:@main/graphviz",
		},
	},
})

local src = "asciidoc-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: a wheel installed with installer, instead of pip.
		sh.run(
			[[
			cd "$SRC"
			sed -i \
				-e '/^build: /a \\tpython3 -m build -wn' \
				-e '/pip install/{s#pip install --root#installer -d#;s#\.$#dist/*.whl#}' \
				Makefile.in
			autoconf
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--docdir=/usr/share/doc/asciidoc" })
		autotools.make(src, { "build" })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- As Arch Linux: the program, the documentation (whose man pages a2x
	-- makes) and asciidoc's API module.
	sh.run(
		[[
		cd "$SRC"
		make DESTDIR="$ROOT" install
		make DESTDIR="$ROOT" docs
		install -Dm644 -t "$ROOT/usr/share/man/man1/" doc/*.1
		platlib="$(python3 -c 'import sysconfig; print(sysconfig.get_paths()["platlib"])')"
		install -Dm644 -t "$ROOT$platlib/asciidoc/" asciidoc/api.py
	]],
		{ SRC = src }
	)
	if sub == "docs" then
		files.keep({ "usr/share/doc/asciidoc" })
	else
		files.remove({ "usr/share/doc/asciidoc" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[test -n "$(ls -A "$ROOT/usr/share/doc/asciidoc")"]])
		return true
	end
	-- Upstream's `make test` (Arch Linux's check): the doctests, the pytest
	-- suite and the regression tests (with graphviz and source-highlight,
	-- as Arch Linux's checkdepends); the filters whose tools are missing
	-- (dblatex, lilypond) are skipped by the tests themselves. Then the
	-- installed program renders a document, a graph through the graphviz
	-- filter and a listing through the source-highlight filter.
	sh.run(
		[[
		cd "$SRC"
		python3 -m asciidoc.asciidoc --doctest
		python3 -m pytest -p no:cacheprovider
		python3 tests/testasciidoc.py run
		cd - >/dev/null
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		echo 'Hello *world*' |
			PYTHONPATH="$site" "$ROOT/usr/bin/asciidoc" -s -o - - |
			grep -F "<strong>world</strong>"
		test -f "$ROOT/usr/share/man/man1/asciidoc.1"
		w="$(mktemp -d "$PWD/asciidoc-test.XXXXXX")"
		cat > "$w/g.txt" <<'TXT'
["graphviz", "g.png"]
---------------------------------------------------------------------
digraph G { a -> b; }
---------------------------------------------------------------------
TXT
		PYTHONPATH="$site" "$ROOT/usr/bin/asciidoc" -o "$w/g.html" "$w/g.txt"
		test -s "$w/g.png"
		cat > "$w/s.txt" <<'TXT'
[source,c]
---------------------------------------------------------------------
int main(void) { return 0; }
---------------------------------------------------------------------
TXT
		PYTHONPATH="$site" "$ROOT/usr/bin/asciidoc" -a source-highlighter=source-highlight \
			-o "$w/s.html" "$w/s.txt"
		grep 'return' "$w/s.html" | grep -qi '<font\|<span\|<b>'
		rm -rf "$w"
	]],
		{ SRC = src }
	)
	return true
end
