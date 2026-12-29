local version = ZOI.VERSION or "2.30"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"265f71fcd80a160b48b9572c4ca326c26a45032fbca69be3f3b6e60af136152daa22884e097ef719db950607425eb0e8c7f8714047f2476000301fd2b76c3806"
-- Upstream publishes no signatures; the release is pinned by hash, which
-- Gentoo's Manifest and Alpine's APKBUILD both list.

-- As Arch Linux builds its links pkgbase: built twice from one tree, first
-- with graphics (X11 and the framebuffer; JPEG, PNG, TIFF and WebP images)
-- as xlinks, then text-only as links. Split as Arch Linux: main (links) and
-- xlinks (the graphical binary, its manual page link, Arch's desktop entry
-- in files/ and upstream's icons). Upstream has no tests (Arch runs none);
-- test() renders a local page with the staged browsers.

metadata({
	name = "links",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "A text WWW browser, similar to Lynx",
	title = "Links",
	long_description = [[
Links is a small web browser for the terminal, with menus, tables, frames and downloads in the background.

Its graphical variant, `xlinks`, opens a window and also shows images and fonts.

Links does not run JavaScript, so websites that need it do not work.
]],
	screenshots = {
		{ url = "https://links.twibright.com/shots/shot4.png", caption = "A web page in graphics mode" },
	},
	categories = { "internet" },
	website = "https://links.twibright.com/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mikulas Patocka and the Twibright Labs links developers",
		website = "https://links.twibright.com/",
	},
	sub_packages = { "main", "xlinks" },
	main_subs = { "main" },
	sub_bins = {
		main = { "links" },
		xlinks = { "xlinks" },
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
			commands = { "links" },
			hints = { dnf = "links", pacman = "links" },
		},
		xlinks = {
			commands = { "xlinks" },
			hints = { pacman = "xlinks" },
		},
	},
	tags = { "c", "cli", "web-browser", "networking" },
	sources = {
		{
			url = "https://links.twibright.com/download/links-" .. version .. ".tar.bz2",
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
					"zoi:@core/brotli:dev",
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gpm",
					"zoi:@core/libevent",
					-- xlinks' image formats and X11 output
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/brotli:libs",
					"zoi:@core/bzip2",
					"zoi:@core/glibc",
					"zoi:@core/gpm",
					"zoi:@core/libevent",
					"zoi:@core/openssl",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			xlinks = {
				required = {
					"zoi:@core/brotli:libs",
					"zoi:@core/bzip2",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/glibc",
					"zoi:@core/gpm",
					"zoi:@core/libevent",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libwebp",
					"zoi:@core/links",
					"zoi:@core/openssl",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
})

local src = "links-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# Arch Linux's patch: builds with current GCC; and Arch's
			# configure.in edit (verbatim, with its stray slash).
			patch -Np1 -i "$PKGLUADIR/patches/0001-fix-build-with-recent-gcc.patch"
			sed -i '/AC_PROG_CC/a AC_PROG_CXX/' configure.in
			autoreconf -fi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Options follow Arch Linux: the graphical build first, kept as
	-- xlinks, then the text-mode one (after a clean, so no object from the
	-- graphical build is reused).
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC/intl"
			./gen-intl
			./synclang
		]],
			{ SRC = src }
		)
		autotools.configure(src, {
			"--mandir=/usr/share/man",
			"--disable-javascript",
			"--enable-graphics",
			"--with-x",
			"--with-fb",
		})
		autotools.make(src)
		sh.run(
			[[
			mv "$SRC/links" "$SRC/xlinks"
			make -C "$SRC" clean
		]],
			{ SRC = src }
		)
		autotools.configure(src, {
			"--mandir=/usr/share/man",
			"--disable-javascript",
			"--disable-graphics",
			"--without-x",
			"--without-fb",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "xlinks" then
		sh.run(
			[[
			install -Dm755 "$SRC/xlinks" "$ROOT/usr/bin/xlinks"
			install -dm755 "$ROOT/usr/share/man/man1"
			ln -s links.1 "$ROOT/usr/share/man/man1/xlinks.1"
			install -Dm644 "$PKGLUADIR/files/links.desktop" "$ROOT/usr/share/applications/links.desktop"
			install -dm755 "$ROOT/usr/share/pixmaps"
			install -m644 "$SRC"/links_16x16_1.xpm "$SRC"/links_16x16_2.xpm \
				"$SRC"/links_32x32.xpm "$SRC"/links-48x48.xpm "$ROOT/usr/share/pixmaps/"
		]],
			{ SRC = src }
		)
	else
		autotools.install(src)
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "xlinks" then
		-- The graphical build needs a display for -g; without one it
		-- renders text like links, and it is linked with its image and
		-- X11 libraries.
		sh.run(
			[[
			x="$ROOT/usr/bin/xlinks"
			"$x" -version | grep -qF "$VER"
			for lib in libX11 libjpeg libpng libtiff libwebp; do
				readelf -d "$x" | grep -q "$lib"
			done
			test -f "$ROOT/usr/share/applications/links.desktop"
			test -f "$ROOT/usr/share/pixmaps/links-48x48.xpm"
		]],
			{ VER = version }
		)
		return true
	end
	-- A local page rendered to text: a heading, a table and a link.
	sh.run([[
		l="$ROOT/usr/bin/links"
		! readelf -d "$l" | grep -q libX11
		"$l" -version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/links-test.XXXXXX")"
		export HOME="$w"
		cat > "$w/t.html" <<'HTML'
<html><body><h1>Zoi test</h1>
<table border="1"><tr><td>alpha</td><td>beta</td></tr></table>
<a href="https://example.invalid/">a link</a></body></html>
HTML
		"$l" -dump "$w/t.html" > "$w/out.txt"
		grep -q 'Zoi test' "$w/out.txt"
		grep -q 'alpha.*beta' "$w/out.txt"
		grep -q 'a link' "$w/out.txt"
		rm -rf "$w"
	]], { VER = version })
	return true
end
