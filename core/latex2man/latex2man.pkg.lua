local version = ZOI.VERSION or "1.30"
local sh = REQUIRE("sh")
-- Upstream publishes neither a signature nor a checksum, and its own site
-- was down (503) in December 2026: this is the author's upload to CTAN, an
-- unversioned zip (a new release changes it; prepare() checks the
-- version). The hash was computed by the maintainer from a download.
local sha512 =
	"e9b749cace82f32ff84f7640b189fb71e3934cde9af26838ad651828bc326bc5c10ee28d4bea156393a0c7232c60348269cf04544528e5a8ddc5bc60e5e38bdd"

-- Neither Arch Linux nor the AUR packages latex2man (TeX Live carries
-- it), so it is installed as upstream's Makefile installs it, in system
-- locations: the Perl script in /usr/bin, latex2man.sty and latex2man.cfg
-- in the TeX tree (/usr/share/texmf/tex/latex/latex2man, for TeX Live once
-- it is packaged; latex2man itself does not need them), the manual page
-- and Info manual, and the HTML manual with its style sheet.
--
-- The manual page, Texinfo and HTML manuals are made again from
-- latex2man.tex with the script just built (and makeinfo), as upstream's
-- Makefile makes them, instead of shipping the copies in the tarball. The
-- PDF manual needs pdflatex (TeX Live, not packaged) and is not shipped.
--
-- The tarball has no license text: its README states the license (LPPL,
-- version 1 or later), and files/LICENSE.LPPL-1.3c is the current LPPL
-- from the LaTeX Project (https://www.latex-project.org/lppl/).

metadata({
	name = "latex2man",
	repo = "core",
	version = version,
	revision = "1",
	description = "Translate UNIX manual pages written with LaTeX into man, HTML and Texinfo format",
	website = "https://www.informatik-vollmer.de/software/latex2man.php",
	license = "LPPL-1.0+",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jürgen Vollmer",
		website = "https://www.informatik-vollmer.de/",
	},
	bins = { "latex2man" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "latex2man" },
		hints = { dnf = "texlive-latex2man", pacman = "texlive-binextra", apt = "texlive-extra-utils" },
	},
	tags = { "perl", "cli", "documentation", "man", "latex" },
	sources = {
		{
			url = "https://mirrors.ctan.org/support/latex2man.zip",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/perl",
					"zoi:@core/tar",
					"zoi:@core/texinfo",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
		},
	},
	test = {
		required = {
			"zoi:@core/groff",
		},
	},
})

-- The archive unpacks to latex2man/, without the version.
local src = "latex2man"

function prepare()
	sh.run(
		[[
		cd "$SRC"
		grep -qxF "\$VERSION = \"$VER\";" latex2man
		# Perl from the system, not whichever one is first on PATH.
		sed -i '1s|^#!/usr/bin/env perl$|#!/usr/bin/perl|' latex2man
		head -1 latex2man | grep -qxF '#!/usr/bin/perl'
		# The generated manuals are made again in build().
		rm -f latex2man.1 latex2man.texi latex2man.info latex2man.html latex2man.txt latex2man.pdf
	]],
		{ SRC = src, VER = version }
	)
end

function build()
	-- Upstream's Makefile rules for the manual page and the Texinfo and
	-- HTML manuals.
	sh.run(
		[[
		cd "$SRC"
		perl ./latex2man -M latex2man.tex latex2man.1
		perl ./latex2man -T latex2man.tex latex2man.texi
		makeinfo latex2man.texi
		perl ./latex2man -H -c latex2man.css latex2man.tex latex2man.html
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		install -Dm755 latex2man "$ROOT/usr/bin/latex2man"
		install -Dm644 latex2man.sty latex2man.cfg -t "$ROOT/usr/share/texmf/tex/latex/latex2man"
		install -Dm644 latex2man.info -t "$ROOT/usr/share/info"
		install -Dm644 latex2man.html latex2man.css latex2man.trans -t "$ROOT/usr/share/doc/latex2man"
	]],
		{ SRC = src }
	)
	zman(src .. "/latex2man.1")
	zdoc(src .. "/README")
	zdoc(src .. "/CHANGES")
	zlicense(src .. "/README")
	zlicense("${pkgluadir}/files/LICENSE.LPPL-1.3c")
end

function test()
	-- The staged latex2man reports its version and turns a small LaTeX
	-- manual page into a man page that groff formats, and into HTML; the
	-- regenerated manual page has its NAME section.
	sh.run(
		[=[
		# -V prints the version, then complains about the missing files.
		v="$("$ROOT/usr/bin/latex2man" -V 2>&1 || true)"
		printf '%s\n' "$v" | grep -qF "Version: $VER,"
		w="$(mktemp -d "$PWD/latex2man-test.XXXXXX")"
		cd "$w"
		cat > zoi.tex <<'TEX'
\documentclass{article}
\usepackage{latex2man}
\begin{document}
\begin{Name}{1}{zoi}{Zillowe Foundation}{Package management}{zoi}
\Prog{zoi} -- the Parlex package manager
\end{Name}
\section{Synopsis}
\Prog{zoi} \Arg{command} \oArg{package}
\section{Description}
Zoi installs \textbf{packages} on Parlex.
\end{document}
TEX
		"$ROOT/usr/bin/latex2man" zoi.tex zoi.1
		grep -q '^\.TH "ZOI" "1"' zoi.1
		grep -qF 'Zoi installs' zoi.1
		groff -man -Tutf8 zoi.1 | grep -q 'Parlex package manager'
		"$ROOT/usr/bin/latex2man" -H zoi.tex zoi.html
		grep -qF '<strong>packages</strong>' zoi.html
		cd - >/dev/null
		rm -rf "$w"
		grep -q '^\.SH NAME' "$SRC/latex2man.1"
		test -s "$SRC/latex2man.info"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
