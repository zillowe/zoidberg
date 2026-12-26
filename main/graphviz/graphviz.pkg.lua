local version = ZOI.VERSION or "16.1.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (it ships configure); the hash is upstream's
-- published .sha256 file for it. Arch Linux builds GitLab's archive of the
-- tag (and runs autogen.sh), with sha256sums and b2sums for that archive.
-- Upstream does not sign releases.
local sha256 = "aa41b9b8f670bc5e898b79ea450751c4f8a6c726c5e15b5a76b0e083e88fd823"

-- As Arch Linux builds it (autotools, libdir without a suffix, libtool
-- linking --as-needed): the cairo/pango, gd, ghostscript, librsvg, WebP,
-- xlib, kitty and vt plugins, GTS in neato and sfdp, expat for GraphML, the
-- Qt 6 editor gvedit, the SWIG bindings for Guile, Lua, Perl, Python 3 and
-- Tcl (with Tcl's own libraries: tcldot, tclplan, gdtclft), and the manual
-- pages also as PDFs (groff and ps2pdf). Also built: the poppler plugin
-- (PDF images in graphs), which Arch Linux's build does not get as
-- poppler-glib is not in its build root. Off, as for Arch Linux: the C#
-- (Mono) and R bindings (neither is packaged), Ruby, PHP, Java, Go, D and
-- JavaScript, smyrna (GLUT, GtkGLExt, Glade), the GTK 3 and gdk-pixbuf
-- plugins, LASi, DevIL, AAlib and ANN.
-- Arch Linux ships one package and makes each language and Qt optional
-- (optdepends: they are only loaded by the bindings and gvedit); split here
-- so the main package does not need them:
--   main:   the programs, libraries and plugins, gvpr's library, manual pages
--   dev:    headers, .so links, pkg-config files and the C API manual pages
--   gvedit: the Qt 6 graph editor
--   python, perl, lua, tcl, guile: each language's bindings and their
--           manual page
--   docs:   the documentation (HTML and PDFs), demos and example graphs
-- Arch Linux's install script (dot -c after installs and upgrades, the
-- plugin configuration removed with the package) is Zoi hooks (hooks/):
-- the configuration is rewritten whenever plugins change. The package also
-- has it (config8, which Arch Linux leaves to the script): hooks do not run
-- in build environments, where dot would draw nothing without it.

-- First build: while true, the build goes without @core/gd,
-- @main/ghostscript, @main/kde/qt6/base, @main/librsvg and @main/poppler
-- (they need this package through their own documentation, tests and
-- dependencies, cycles among packages never published before): no gd, gs,
-- rsvg and poppler plugins, no Tcl Gdtclft, no gvedit (its sub-package
-- only has the license) and no manual pages as PDFs (--with-libgd=no,
-- --with-ghostscript=no, --with-rsvg=no, --with-poppler=no, --with-qt=no,
-- --enable-man-pdfs=no). The dependencies only the full build has are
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
	name = "graphviz",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Graph visualization software",
	website = "https://www.graphviz.org/",
	git = "https://gitlab.com/graphviz/graphviz",
	license = "EPL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "AT&T Research and the Graphviz contributors",
		website = "https://www.graphviz.org/",
	},
	sub_packages = { "main", "dev", "gvedit", "python", "perl", "lua", "tcl", "guile", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"acyclic",
			"bcomps",
			"ccomps",
			"circo",
			"cluster",
			"dijkstra",
			"dot",
			"dot2gxl",
			"dot_builtins",
			"dot_sandbox",
			"edgepaint",
			"fdp",
			"gc",
			"gml2gv",
			"graphml2gv",
			"gv2gml",
			"gv2gxl",
			"gvcolor",
			"gvgen",
			"gvmap",
			"gvmap.sh",
			"gvpack",
			"gvpr",
			"gxl2dot",
			"gxl2gv",
			"mm2gv",
			"neato",
			"nop",
			"osage",
			"patchwork",
			"prune",
			"sccmap",
			"sfdp",
			"tred",
			"twopi",
			"unflatten",
			"vimdot",
		},
		dev = {},
		gvedit = { full_build_only("gvedit") },
		python = {},
		perl = {},
		lua = {},
		tcl = {},
		guile = {},
		docs = {},
	},
	sub_provides = {
		main = {
			"libcdt.so",
			"libcgraph.so",
			"libgvc.so",
			"libgvpr.so",
			"libpathplan.so",
			"libxdot.so",
		},
		dev = {},
		gvedit = {},
		python = {},
		perl = {},
		lua = {},
		tcl = {},
		guile = {},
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
			libs = { "libgvc.so.7", "libcgraph.so.10" },
			commands = { "dot", "neato" },
			hints = { dnf = "graphviz", pacman = "graphviz", apt = "graphviz" },
		},
		gvedit = {
			commands = { "gvedit" },
			hints = { dnf = "graphviz-gvedit", pacman = "graphviz" },
		},
	},
	tags = { "c", "graph", "visualization", "graphics", "diagram" },
	sources = {
		{
			url = "https://gitlab.com/api/v4/projects/4207231/packages/generic/graphviz-releases/"
				.. version
				.. "/graphviz-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/expat",
					"zoi:@core/flex",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/groff",
					"zoi:@core/guile",
					"zoi:@core/libpng",
					"zoi:@core/libtool",
					"zoi:@core/libwebp:dev",
					"zoi:@core/lua",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/swig",
					"zoi:@core/tcl",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/zlib",
					"zoi:@main/cairo:dev",
					"zoi:@main/gts:dev",
					"zoi:@main/pango:dev",
					-- ghostscript: also ps2pdf, for the manual pages' PDFs.
					full_build_only(
						"zoi:@core/gd",
						"zoi:@main/ghostscript",
						"zoi:@main/ghostscript:dev",
						"zoi:@main/kde/qt6/base:dev",
						"zoi:@main/librsvg:dev",
						"zoi:@main/poppler:dev"
					),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/libtool",
					"zoi:@core/libwebp",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxrender",
					"zoi:@core/zlib",
					"zoi:@main/cairo",
					"zoi:@main/fonts/gsfonts",
					"zoi:@main/gts",
					"zoi:@main/pango",
					full_build_only(
						"zoi:@core/gd",
						"zoi:@main/ghostscript",
						"zoi:@main/librsvg",
						"zoi:@main/poppler:glib"
					),
				},
				optional = {
					"zoi:@main/graphviz:gvedit: the Qt 6 graph editor",
					"zoi:@main/graphviz:python: Python bindings",
					"zoi:@main/graphviz:perl: Perl bindings",
					"zoi:@main/graphviz:lua: Lua bindings",
					"zoi:@main/graphviz:tcl: Tcl bindings",
					"zoi:@main/graphviz:guile: Guile bindings",
					"zoi:@main/neovim: vimdot (or another vim)",
				},
			},
			dev = {
				required = {
					"zoi:@main/graphviz",
				},
			},
			gvedit = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/graphviz",
					full_build_only("zoi:@main/kde/qt6/base"),
				},
			},
			python = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/graphviz",
				},
			},
			perl = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/perl",
					"zoi:@main/graphviz",
				},
			},
			lua = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/lua",
					"zoi:@main/graphviz",
				},
			},
			tcl = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/tcl",
					"zoi:@main/graphviz",
					-- Gdtclft
					full_build_only("zoi:@core/gd"),
				},
			},
			guile = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/guile",
					"zoi:@main/graphviz",
				},
			},
			docs = {},
		},
	},
})

local src = "graphviz-" .. version
local man3 = "usr/share/man/man3/"

-- Each sub-package's files but main's (relative to the staged root).
local parts = {
	dev = {
		"usr/include",
		"usr/lib/libcdt.so",
		"usr/lib/libcgraph.so",
		"usr/lib/libgvc.so",
		"usr/lib/libgvpr.so",
		"usr/lib/libpathplan.so",
		"usr/lib/libxdot.so",
		"usr/lib/pkgconfig",
		man3 .. "cdt.3",
		man3 .. "cgraph.3",
		man3 .. "expr.3",
		man3 .. "gvc.3",
		man3 .. "gvpr.3",
		man3 .. "pack.3",
		man3 .. "pathplan.3",
		man3 .. "xdot.3",
	},
	-- Nothing without Qt (the first build).
	gvedit = {
		full_build_only("usr/bin/gvedit", "usr/share/graphviz/gvedit", "usr/share/man/man1/gvedit.1"),
	},
	python = {
		"usr/lib/graphviz/python3",
		"usr/lib/python3*",
		man3 .. "gv.3python",
	},
	perl = {
		"usr/lib/graphviz/perl",
		"usr/lib/perl5",
		man3 .. "gv.3perl",
	},
	lua = {
		"usr/lib/graphviz/lua",
		"usr/lib/lua",
		man3 .. "gv.3lua",
	},
	tcl = {
		"usr/lib/graphviz/tcl",
		"usr/lib/tcl*",
		man3 .. "gv.3tcl",
		man3 .. "tcldot.3tcl",
		-- Gdtclft's, only installed with gd.
		full_build_only(man3 .. "gdtclft.3tcl"),
	},
	guile = {
		"usr/lib/graphviz/guile",
		man3 .. "gv.3guile",
	},
	docs = {
		"usr/share/doc/graphviz",
		"usr/share/graphviz/demo",
		"usr/share/graphviz/graphs",
	},
}

function build()
	once.run("built", function()
		sh.run(
			[[
			export LIBPOSTFIX=/
			export CXXFLAGS="${CXXFLAGS:-} -fPIC -fpermissive"
			cd "$SRC" && ./configure --prefix=/usr \
				--disable-static \
				--enable-ltdl \
				--enable-man-pdfs=$FULL \
				--enable-swig=yes \
				--enable-guile=yes \
				--enable-lua=yes \
				--enable-perl=yes \
				--disable-python \
				--enable-python3=yes \
				--enable-tcl=yes \
				--with-tclsh=/usr/bin/tclsh \
				--enable-sharp=no \
				--enable-d=no \
				--enable-go=no \
				--enable-java=no \
				--enable-javascript=no \
				--enable-php=no \
				--enable-r=no \
				--enable-ruby=no \
				--with-expat=yes \
				--with-webp=yes \
				--with-poppler=$FULL \
				--with-rsvg=$FULL \
				--with-ghostscript=$FULL \
				--with-pangocairo=yes \
				--with-freetype2=yes \
				--with-libgd=$FULL \
				--with-gts=yes \
				--with-qt=$FULL \
				--with-x \
				--with-sfdp=yes \
				--with-ortho=yes \
				--with-digcola=yes \
				--with-ipsepcola=yes \
				--with-lasi=no \
				--with-gdk=no \
				--with-gdk-pixbuf=no \
				--with-gtk=no \
				--with-gtkgl=no \
				--with-gtkglext=no \
				--with-glade=no \
				--with-glut=no \
				--with-smyrna=no \
				--with-ann=no \
				--with-devil=no \
				--with-aalib=no >configure.out || { cat configure.out; exit 1; }
			cat configure.out
			# Each binding and plugin is required, not left off when not
			# found (configure's summary).
			for f in gts expat x pangocairo webp xlib \
				gv_guile gv_lua gv_perl gv_python3 gv_tcl tcldot; do
				grep -Eq "^  $f: +Yes" configure.out
			done
			if [ "$FULL" = yes ]; then
				for f in qt gd ghostscript poppler rsvg gdtclft; do
					grep -Eq "^  $f: +Yes" configure.out
				done
			fi
		]],
			{ SRC = src, FULL = first_build and "no" or "yes" }
		)
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		# Arch Linux's fix: Tcl's copy of the libraries becomes a link to
		# Graphviz's own.
		for d in "$ROOT"/usr/lib/tcl*/graphviz; do
			rm -r "$d"
			ln -s ../graphviz/tcl "$d"
		done
		# The Lua module goes where Lua looks for it (Arch Linux leaves it
		# directly in /usr/lib/lua).
		luaver="$(lua -e 'print((_VERSION:gsub("Lua ", "")))')"
		install -d "$ROOT/usr/lib/lua/$luaver"
		mv "$ROOT/usr/lib/lua/gv.so" "$ROOT/usr/lib/lua/$luaver/gv.so"
	]])
	if parts[sub] then
		files.keep(parts[sub])
	else
		local others = {}
		for _, paths in pairs(parts) do
			for _, path in ipairs(paths) do
				table.insert(others, path)
			end
		end
		files.remove(others)
		-- The plugins' configuration names them without their directory.
		sh.run([[
			LD_LIBRARY_PATH="$ROOT/usr/lib" GVBINDIR="$ROOT/usr/lib/graphviz" "$ROOT/usr/bin/dot" -c
			test -s "$ROOT/usr/lib/graphviz/config8"
		]])
		for _, hook in ipairs({ "graphviz-config", "graphviz-remove-config" }) do
			zcp("${pkgluadir}/hooks/" .. hook .. ".hook.yaml", "${pkgstore}/hooks/" .. hook .. ".hook.yaml")
		end
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- Arch Linux runs no check() (upstream's suite is pytest with many
	-- extra tools). The staged plugins are configured in a copy of their
	-- directory (as the hook does with dot -c), then a small graph is laid
	-- out and rendered to SVG (core), PNG with cairo and with gd, and PDF.
	local prelude = [[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		w="$(mktemp -d "$PWD/graphviz-test.XXXXXX")"
		cp -a "$ROOT/usr/lib/graphviz" "$w/plugins"
		export GVBINDIR="$w/plugins"
		"$ROOT/usr/bin/dot" -c
	]]
	local checks = {
		main = prelude .. [[
			test -s "$w/plugins/config8"
			# The packaged one is the same, and has no build path in it.
			cmp "$ROOT/usr/lib/graphviz/config8" "$w/plugins/config8"
			if grep -F "$ROOT" "$ROOT/usr/lib/graphviz/config8"; then exit 1; fi
			cat > "$w/t.gv" <<'GV'
digraph G {
	rankdir=LR;
	a [label="Zoi", shape=box, style=filled, fillcolor=lightblue];
	a -> b -> c;
	a -> c [color=red];
}
GV
			"$ROOT/usr/bin/dot" -V 2>&1 | grep -q "$VER"
			"$ROOT/usr/bin/dot" -Tsvg "$w/t.gv" -o "$w/t.svg"
			grep -q '<svg' "$w/t.svg"
			grep -q '>Zoi</text>' "$w/t.svg"
			"$ROOT/usr/bin/dot" -Tpng:cairo "$w/t.gv" -o "$w/t.png"
			head -c 8 "$w/t.png" | od -An -tx1 | grep -q '89 50 4e 47 0d 0a 1a 0a'
			if [ "$FIRST_BUILD" = 0 ]; then
				"$ROOT/usr/bin/dot" -Tpng:gd "$w/t.gv" -o "$w/t-gd.png"
				head -c 4 "$w/t-gd.png" | grep -q PNG
			fi
			"$ROOT/usr/bin/dot" -Tpdf "$w/t.gv" -o "$w/t.pdf"
			head -c 5 "$w/t.pdf" | grep -q '%PDF'
			"$ROOT/usr/bin/dot" -Twebp "$w/t.gv" -o "$w/t.webp"
			head -c 12 "$w/t.webp" | grep -q WEBP
			for engine in neato fdp sfdp circo twopi osage patchwork; do
				"$ROOT/usr/bin/dot" -K"$engine" -Tsvg "$w/t.gv" | grep -q '<svg'
			done
			# The plugins Arch Linux has, and the poppler one (the first
			# build has no gd, gs, poppler and rsvg plugins).
			for p in core dot_layout kitty neato_layout pango vt webp xlib; do
				test -e "$ROOT/usr/lib/graphviz/libgvplugin_$p.so.8"
			done
			if [ "$FIRST_BUILD" = 0 ]; then
				for p in gd gs poppler rsvg; do
					test -e "$ROOT/usr/lib/graphviz/libgvplugin_$p.so.8"
				done
				"$ROOT/usr/bin/dot" -P | grep -q 'rsvg'
			fi
			echo 'digraph { x -> y }' | "$ROOT/usr/bin/gvpr" -c 'N[$.name=="x"]{label="X"}' | grep -q 'label=X'
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/graphviz/gvc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libgvc)" = "$VER"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libcgraph libcdt libpathplan libxdot libgvpr
		]],
		-- The first build has no gvedit (no Qt).
		gvedit = [[
			if [ "$FIRST_BUILD" = 0 ]; then
				readelf -d "$ROOT/usr/bin/gvedit" | grep -q 'libQt6Widgets'
				test -s "$ROOT/usr/share/graphviz/gvedit/attrs.txt"
			fi
		]],
		-- Each binding loads with the libraries of the same build tree and
		-- makes and writes a graph (layouts need the plugins, tested with
		-- main).
		python = [[
			export LD_LIBRARY_PATH="$(find "$SRC/lib" -type d -name .libs | tr '\n' :)"
			site="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
			PYTHONPATH="$site" python3 -c '
import gv
g = gv.digraph("G")
gv.edge(g, "a", "b")
assert gv.write(g, "t.gv")
'
			grep -q 'a -> b' t.gv && rm t.gv
		]],
		perl = [[
			export LD_LIBRARY_PATH="$(find "$SRC/lib" -type d -name .libs | tr '\n' :)"
			perl -I"$(ls -d "$ROOT"/usr/lib/perl5/*/vendor_perl)" -Mgv -e 'my $g = gv::digraph("G"); gv::edge($g, "a", "b"); exit(gv::write($g, "t.gv") ? 0 : 1)'
			grep -q 'a -> b' t.gv && rm t.gv
		]],
		lua = [[
			export LD_LIBRARY_PATH="$(find "$SRC/lib" -type d -name .libs | tr '\n' :)"
			LUA_CPATH="$(ls -d "$ROOT"/usr/lib/lua/*/)?.so" lua -e 'local gv = require("gv"); local g = gv.digraph("G"); gv.edge(g, "a", "b"); assert(gv.write(g, "t.gv"))'
			grep -q 'a -> b' t.gv && rm t.gv
		]],
		-- addedge only joins nodes that exist.
		tcl = [[
			export LD_LIBRARY_PATH="$(find "$SRC/lib" -type d -name .libs | tr '\n' :)"
			test -L "$(ls -d "$ROOT"/usr/lib/tcl*/graphviz)"
			echo 'lappend auto_path $env(D); package require Tcldot; set g [dotnew digraph]; $g addnode a; $g addnode b; $g addedge a b; puts [$g listnodes]; puts ok' \
				| D="$ROOT/usr/lib/graphviz/tcl" tclsh | grep -qx ok
		]],
		guile = [[
			test -e "$ROOT/usr/lib/graphviz/guile/libgv_guile.so"
			readelf -d "$ROOT/usr/lib/graphviz/guile/libgv_guile.so" | grep -q 'libguile-3.0'
		]],
		docs = [[
			test -s "$ROOT/usr/share/doc/graphviz/index.html"
			# No manual pages as PDFs without ps2pdf (the first build).
			if [ "$FIRST_BUILD" = 0 ]; then
				test -s "$ROOT/usr/share/doc/graphviz/dot.1.pdf"
			fi
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], {
			SRC = src,
			VER = version,
			FIRST_BUILD = first_build and "1" or "0",
		})
	end
	return true
end
