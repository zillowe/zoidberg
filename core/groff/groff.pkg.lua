local version = ZOI.VERSION or "1.25.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"a99dc11ff2398c13a2b644dca42b128e59e1ddb6ff73bfabd720953c785f85eda09a76d2ce92bc850365a658334af862c22d4ea00e1136616c50695eaa2b1e63"
-- Release signing key (G. Branden Robinson), listed in Arch Linux's validpgpkeys.
local signing_key = "8773D61D68E30E072B10DC1AD19E9C7D71266DCE"

-- As Arch Linux builds it (1.24.2 there; 1.25.0 here), with its site.tmac
-- and upstream's test suite and gxditview (the X11 previewer; libXaw is
-- optional, as in Arch). Beyond Arch, preconv detects the input's charset
-- with uchardet. Netpbm (@core/netpbm) is a build dependency, as Arch,
-- and optional at run time: pre-grohtml converts images with its tools
-- (pnmcut, pnmcrop, pnmtopng), with Ghostscript (see build()).

metadata({
	name = "groff",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "GNU troff text-formatting system",
	website = "https://www.gnu.org/software/groff/groff.html",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = {
		"eqn",
		"geqn",
		"groff",
		"grops",
		"grotty",
		"gtbl",
		"neqn",
		"nroff",
		"pic",
		"preconv",
		"soelim",
		"tbl",
		"troff",
		"zsoelim",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "groff" },
		hints = { dnf = "groff-base", pacman = "groff" },
	},
	tags = { "cpp", "cli", "documentation", "typesetting" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/groff/groff-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/groff/groff-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/groff/groff-" .. version .. ".tar.gz",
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
					-- Arch packaging assumes the base-devel group
					"zoi:@core/bison",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/m4",
					"zoi:@core/make",
					-- configure looks for its image tools, as Arch Linux
					"zoi:@core/netpbm",
					"zoi:@core/perl",
					"zoi:@core/texinfo",
					-- preconv's charset detection
					"zoi:@core/uchardet",
					-- gxditview
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxaw:dev",
					"zoi:@core/xorg/libxmu:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/perl",
			-- preconv
			"zoi:@core/uchardet",
		},
		-- As Arch Linux: only gxditview needs X11.
		optional = {
			"zoi:@core/netpbm: images in HTML output (grohtml, man -H)",
			"zoi:@core/xorg/libxaw: gxditview, the X11 previewer",
		},
	},
})

local src = "groff-" .. version

function build()
	-- gxditview with its X resources where Arch Linux puts them, and
	-- preconv with uchardet, both named explicitly. Ghostscript is not
	-- looked for (as Gentoo without its postscript feature): it only makes
	-- the images of the HTML and PDF documentation, which is not shipped
	-- (as Arch's !docs); netpbm's tools are found.
	-- Serial make: groff's build is not reliably parallel.
	sh.run(
		[[
		cd "$SRC"
		export ac_cv_prog_XPMTOPPM=missing GHOSTSCRIPT=missing ac_cv_prog_ac_ct_GHOSTSCRIPT=missing
		./configure --prefix=/usr --with-x \
			--with-appresdir=/usr/share/X11/app-defaults --with-uchardet
		make
	]],
		{ SRC = src }
	)
end

function package()
	autotools.install(src)
	sh.run([[
		# Compatibility links, as Arch Linux.
		ln -sf eqn "$ROOT/usr/bin/geqn"
		ln -sf tbl "$ROOT/usr/bin/gtbl"
		ln -sf soelim "$ROOT/usr/bin/zsoelim"

		# Arch Linux's site.tmac: plain ASCII quotes and dashes in manual
		# pages rendered for terminals.
		cat "$PKGLUADIR/files/site.tmac" >> "$ROOT/usr/share/groff/site-tmac/man.local"
		cat "$PKGLUADIR/files/site.tmac" >> "$ROOT/usr/share/groff/site-tmac/mdoc.local"

		# No docs, no empty directories.
		rm -rf "$ROOT/usr/share/doc" "$ROOT/usr/share/info/dir"
		find "$ROOT" -type d -empty -delete
	]])

	-- GPL-3.0-or-later overall; the man pages are also under the FDL, two
	-- libgroff files under the LGPLv3. LICENSES lists which file is under
	-- what, including the public-domain and BSD-style parts.
	zlicense(src .. "/COPYING")
	zlicense(src .. "/FDL")
	zlicense(src .. "/LGPLv3")
	zlicense(src .. "/LICENSES")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it (serially, like the
	-- build); then the staged groff renders a manual page with a table to
	-- text and to PostScript.
	sh.run([[make -C "$SRC" check]], { SRC = src })
	sh.run([[
		export PATH="$ROOT/usr/bin:$PATH" GROFF_FONT_PATH="$ROOT/usr/share/groff/current/font" GROFF_TMAC_PATH="$ROOT/usr/share/groff/current/tmac:$ROOT/usr/share/groff/site-tmac"
		groff --version | grep -qF "$VER"
		grep -q 'pnmcrop' "$SRC/config.log"
		test -x "$ROOT/usr/bin/gxditview"
		readelf -d "$ROOT/usr/bin/gxditview" | grep -q 'NEEDED.*libXaw'
		readelf -d "$ROOT/usr/bin/preconv" | grep -q 'NEEDED.*libuchardet'
		w="$(mktemp -d "$PWD/groff-test.XXXXXX")"
		cd "$w"
		cat > t.1 <<'MAN'
.TH ZOI 1
.SH NAME
zoi \- test page
.SH TABLE
.TS
l l.
alpha	one
beta	two
.TE
MAN
		groff -t -man -Tutf8 t.1 > t.txt
		grep -q 'NAME' t.txt
		grep -q 'beta.*two' t.txt
		groff -t -man -Tps t.1 | head -1 | grep -q '^%!PS'
		cd - >/dev/null
		rm -rf "$w"
	]], { VER = version, SRC = src })
	return true
end
