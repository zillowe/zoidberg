local version = ZOI.VERSION or "6.0.6"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge); the hash matches Alpine Linux's
-- APKBUILD and Gentoo's Manifest (SHA512). Arch Linux builds the git tag.
-- Upstream signs nothing.
local sha512 =
	"a920ba07085f0baf666786445202ce5be52204f83ad5d856001f08a1b85eefe2d163c625cd89b4d45260739c7872c5932c648393bd998e9ebbd99763f747ca4a"

-- gnuplot, as Arch Linux builds it: GNU readline, the bitmap terminals,
-- the cairo (pngcairo, pdfcairo, ...) and WebP terminals, gd (png, gif,
-- jpeg), the Qt 6 terminal (gnuplot_qt), X11 (gnuplot_x11), the Lua/TikZ
-- terminal (with main/lua54: Lua 5.4, as Arch Linux), libcaca, libcerf's
-- special functions, and the helper programs in /usr/bin. Differences: the
-- wxWidgets terminal is off (wxWidgets is not packaged); the LaTeX support
-- files and the Texinfo manual are not installed (they need TeX Live and
-- Emacs); Arch's gnuplot-demos (the demo scripts) are not shipped. The
-- help file (gnuplot.gih) and the manual page are. libqalculate plots
-- through it.

metadata({
	name = "gnuplot",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Plotting package which outputs to X11, PostScript, PNG, GIF, and others",
	website = "http://www.gnuplot.info/",
	git = "https://git.code.sf.net/p/gnuplot/gnuplot-main",
	license = "LicenseRef-Gnuplot",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas Williams, Colin Kelley and the gnuplot developers",
		website = "http://www.gnuplot.info/",
	},
	bins = { "gnuplot", "gnuplot_qt", "gnuplot_x11" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gnuplot" },
		hints = { dnf = "gnuplot", pacman = "gnuplot", apt = "gnuplot" },
	},
	tags = { "c", "plotting", "graphics", "science" },
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/gnuplot/gnuplot-" .. version .. ".tar.gz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/gnuplot/gnuplot-" .. version .. ".tar.gz/sha512/"
					.. sha512
					.. "/gnuplot-"
					.. version
					.. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/gd",
					"zoi:@core/glib2:devel",
					"zoi:@core/libwebp:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
					"zoi:@core/texinfo",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/cairo:dev",
					"zoi:@main/kde/qt6-5compat:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-svg:dev",
					"zoi:@main/kde/qt6-tools",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/libcaca:dev",
					"zoi:@main/libcerf:dev",
					"zoi:@main/lua54",
					"zoi:@main/pango:dev",
					-- gdlib.pc requires these.
					"zoi:@core/libtiff:dev",
					"zoi:@core/xorg/libxpm:dev",
					"zoi:@main/libavif:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/libimagequant:dev",
					"zoi:@main/libraqm:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/gd",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libwebp",
			"zoi:@core/readline",
			"zoi:@core/xorg/libx11",
			"zoi:@main/cairo",
			"zoi:@main/kde/qt6-5compat",
			"zoi:@main/kde/qt6-base",
			"zoi:@main/kde/qt6-svg",
			"zoi:@main/libcaca",
			"zoi:@main/libcerf",
			"zoi:@main/lua54",
			"zoi:@main/pango",
		},
	},
})

local src = "gnuplot-" .. version

function build()
	once.run("built", function()
		sh.run([[
			cd "$SRC"
			export LUA_CFLAGS="$(pkg-config --cflags lua54)" LUA_LIBS="$(pkg-config --libs lua54)"
			# configure picks gnu++11 with GCC 16; Qt 6 needs C++17.
			./configure CXX='g++ -std=gnu++17' --prefix=/usr \
				--libexecdir=/usr/bin \
				--with-gihdir=/usr/share/gnuplot \
				--with-readline=gnu \
				--with-bitmap-terminals \
				--with-caca \
				--with-qt \
				--with-lua \
				--disable-wxwidgets \
				--without-latex
			make -j"$(nproc)" pkglibexecdir=/usr/bin
		]], { SRC = src })
	end)
end

function package()
	sh.run([[make -C "$SRC" pkglibexecdir=/usr/bin DESTDIR="$ROOT" install]], { SRC = src })
	zlicense(src .. "/Copyright")
end

function test()
	-- The staged gnuplot draws with its dumb, pngcairo, gd and Lua/TikZ
	-- terminals and evaluates a libcerf function; the caca terminal, the Qt
	-- and X11 helpers link their libraries.
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib" GNUPLOT_LIB="$ROOT/usr/share/gnuplot/${VER%.*}"
		export GNUPLOT_LUA_DIR="$GNUPLOT_LIB/lua"
		gp="$ROOT/usr/bin/gnuplot"
		"$gp" --version | grep -q "gnuplot ${VER%.*}"
		"$gp" -e 'set terminal dumb 40 12; plot sin(x)' | grep -q '\*'
		"$gp" -e 'set terminal pngcairo size 64,48; set output "t1.png"; plot sin(x)'
		"$gp" -e 'set terminal png size 64,48; set output "t2.png"; plot cos(x)'
		"$gp" -e 'set terminal lua tikz; set output "t.tex"; plot x'
		# libcerf: the normalised Voigt profile at its centre, 1/sqrt(2 pi).
		"$gp" -e 'print VP(0, 1, 0)' 2>&1 | grep -q '0.39894'
		for f in t1.png t2.png; do head -c 8 "$f" | od -An -tx1 | grep -q '89 50 4e 47'; done
		grep -q 'tikzpicture' t.tex
		readelf -d "$ROOT/usr/bin/gnuplot_qt" | grep -q 'NEEDED.*libQt6Widgets'
		readelf -d "$ROOT/usr/bin/gnuplot_x11" | grep -q 'NEEDED.*libX11'
		readelf -d "$gp" | grep -q 'NEEDED.*libcaca'
		test -f "$ROOT/usr/share/gnuplot/gnuplot.gih"
		rm -f t1.png t2.png t.tex
	]], { VER = version })
	return true
end
