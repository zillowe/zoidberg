local version = ZOI.VERSION or "1.3.15"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha256sums (no SHA-512 of this release is published
-- by Arch, Alpine, Fedora or Gentoo). Upstream publishes no signature.
local sha256 = "c6bc8b4252724665297f7cad0c55897285c673f9b8e6db3522ace833593fe0b1"

-- As Arch Linux builds it (the direct-threaded virtual machine, no
-- comparison renderer), with the test fix it applies (patches/, upstream
-- pull request 97), and the documentation in the docs sub-package, as Arch
-- Linux's graphite-docs: the manual and the GTF description (HTML, with
-- asciidoc's a2x) and the Doxygen API reference (HTML, with Graphviz's
-- graphs). Left off: their PDF versions (dblatex and TeX Live, not
-- packaged); without pdflatex upstream's docs target leaves out the API
-- reference, so Doxygen is run on its configuration here. @core/harfbuzz
-- links it (-Dgraphite2=enabled), as in Arch Linux.

-- First build: while true, the build goes without @main/graphviz
-- (graphviz needs this package through harfbuzz and pango, a cycle among
-- packages never published before): the API reference has no graphs
-- (Doxygen's HAVE_DOT = NO). The dependencies only the full build has are
-- wrapped in full_build_only(...), last in their lists. Set false after
-- the first publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "graphite",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Smart font system for the complex scripts of lesser-known languages",
	website = "https://graphite.sil.org/",
	git = "https://github.com/silnrsi/graphite",
	license = "LGPL-2.1-or-later OR MPL-2.0 OR GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "SIL International",
		website = "https://graphite.sil.org/",
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		docs = {},
	},
	sub_provides = {
		main = { "libgraphite2.so" },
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
			libs = { "libgraphite2.so.3" },
			hints = { dnf = "graphite2", pacman = "graphite" },
		},
	},
	tags = { "c++", "library", "font", "text", "shaping" },
	sources = {
		{
			url = "https://github.com/silnrsi/graphite/releases/download/"
				.. version
				.. "/graphite2-"
				.. version
				.. ".tgz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the documentation
					"zoi:@core/asciidoc",
					"zoi:@core/cmake",
					"zoi:@core/doxygen",
					-- the tests' font handling
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/python",
					full_build_only("zoi:@main/graphviz"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			docs = {},
		},
	},
})

local src = "graphite2-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
			"-DCMAKE_SKIP_INSTALL_RPATH=ON",
			"-DGRAPHITE2_COMPARE_RENDERER=OFF",
			"-DGRAPHITE2_VM_TYPE=direct",
		})
		cmake.build("build")
		-- The manual and GTF.html (a2x), then the API reference: the
		-- configuration reads ../../include, from a directory two levels
		-- inside the source tree; no LaTeX output.
		sh.run(
			[[
			cmake --build build -t docs -j1
			mkdir -p "$SRC/apidoc/doc"
			cd "$SRC/apidoc/doc"
			{
				cat ../../doc/public.cfg
				echo 'GENERATE_LATEX = NO'
				# No graphs without dot (the first build).
				if [ "$FIRST_BUILD" = 1 ]; then
					echo 'HAVE_DOT = NO'
				fi
			} | doxygen -
		]],
			{ SRC = src, FIRST_BUILD = first_build and "1" or "0" }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "docs" then
		-- As Arch Linux's graphite-docs, without the PDFs.
		sh.run(
			[[
			d="$ROOT/usr/share/doc/graphite"
			install -d "$d/api"
			cp -r "$SRC/apidoc/doc/doxygen/html" "$d/api/"
			cp build/doc/GTF.html build/doc/manual.html "$d/"
		]],
			{ SRC = src }
		)
	else
		cmake.install("build")
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run(
			[[
			d="$ROOT/usr/share/doc/graphite"
			test -s "$d/api/html/index.html"
			test -s "$d/manual.html"
			test -s "$d/GTF.html"
			# Graphviz's include graphs (and their legend); none on the
			# first build.
			if [ "$FIRST_BUILD" = 0 ]; then
				find "$d/api/html" -name '*__incl.*' -o -name 'graph_legend*' | grep -q .
			fi
		]],
			{ FIRST_BUILD = first_build and "1" or "0" }
		)
		return true
	end
	-- Upstream's tests (as Arch Linux's check()), then the staged library.
	sh.run(
		[[
		# Without the six comparisons made with fontTools (not packaged).
		ctest --test-dir build --output-on-failure -j"$(nproc)" -E '^(padauk|charis|anna|scher|awami)cmp[0-9]+$'
		test -e "$ROOT/usr/lib/libgraphite2.so.3"
		test -f "$ROOT/usr/include/graphite2/Font.h"
		# Its version there is the library's, not the release's.
		pkg-config --print-errors --with-path="$ROOT/usr/lib/pkgconfig" --exists graphite2
	]]
	)
	return true
end
