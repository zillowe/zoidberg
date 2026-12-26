local version = ZOI.VERSION or "0.6.15"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha256 = "154b120dd897d6411a55e5a2833044807eaf31a61412df601384be6fd101ed8f"
-- The release asset is not signed. The sha256 is the one in Arch Linux's
-- PKGBUILD.

-- As Arch Linux builds it (Debian's patches for the <date> of man pages
-- and SOURCE_DATE_EPOCH, the db2* aliases, Fedora's db2html script): jw
-- and the docbook2* programs, which turn SGML DocBook into HTML, man pages,
-- Texinfo, text and print formats with openjade and the DSSSL style
-- sheets. With no centralized catalog in /etc/sgml (see sgml-common), jw
-- uses every catalog under /usr/share/sgml.
--
-- docbook2man and docbook2texi need perl/sgmls (sgmlspl), docbook2txt
-- lynx (core/lynx), and docbook2pdf/ps/dvi jadetex (TeX Live): optional, as
-- in Arch Linux; TeX Live is not packaged.

metadata({
	name = "utils",
	repo = "core/docbook",
	version = version,
	revision = "2",
	description = "Shell scripts to manage DocBook documents",
	website = "https://github.com/devexp-db/docbook-utils",
	git = "https://github.com/devexp-db/docbook-utils",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eric Bischoff, Jochem Huhmann, Tim Waugh and the docbook-utils contributors",
		website = "https://github.com/devexp-db/docbook-utils",
	},
	bins = {
		"db2dvi",
		"db2html",
		"db2man",
		"db2pdf",
		"db2ps",
		"db2rtf",
		"db2tex",
		"db2texi",
		"db2txt",
		"docbook2dvi",
		"docbook2html",
		"docbook2man",
		"docbook2pdf",
		"docbook2ps",
		"docbook2rtf",
		"docbook2tex",
		"docbook2texi",
		"docbook2txt",
		"jw",
		"sgmldiff",
	},
	replaces = { "@core/docbook-utils<=0.6.15" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "docbook2man" },
		hints = { dnf = "docbook-utils", pacman = "docbook-utils", apt = "docbook-utils" },
	},
	tags = { "sgml", "docbook", "documentation", "cli" },
	sources = {
		{
			url = "https://github.com/devexp-db/docbook-utils/releases/download/v"
				.. version
				.. "/docbook-utils-"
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
					"zoi:@core/docbook/dsssl",
					"zoi:@core/docbook/sgml31",
					"zoi:@core/make",
					"zoi:@core/openjade",
					"zoi:@core/opensp",
					"zoi:@core/patch",
					"zoi:@core/perl/sgmls",
					"zoi:@core/sgml-common",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/docbook/dsssl",
			"zoi:@core/docbook/sgml31",
			"zoi:@core/openjade",
			"zoi:@core/opensp",
			"zoi:@core/sgml-common",
		},
		optional = {
			"zoi:@core/lynx: for conversion to text",
			"zoi:@core/perl/sgmls: for conversion to man and texinfo",
		},
	},
	test = {
		required = {
			"zoi:@core/docbook/dsssl",
			"zoi:@core/docbook/sgml31",
			"zoi:@core/openjade",
			"zoi:@core/opensp",
			"zoi:@core/sgml-common",
			"zoi:@core/docbook/sgml",
			"zoi:@core/lynx",
			"zoi:@core/perl/sgmls",
		},
	},
})

local src = "docbook-utils-" .. version

function prepare()
	sh.run(
		[[
		for p in 0001-bug-214982.patch 0002-source-date-epoch.patch; do
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p"
		done
	]],
		{ SRC = src }
	)
end

function build()
	-- The makefiles read the centralized catalog, which Zoi's packages do not
	-- have (see sgml-common): each package's own instead, as jw does.
	sh.run(
		[[
		catalogs="$(find /usr/share/sgml -name catalog | sort | tr '\n' ':')"
		sed -i "s|SGML_CATALOG_FILES=/etc/sgml/catalog|SGML_CATALOG_FILES=${catalogs%:}|" \
			"$SRC"/doc/HTML/Makefile.in "$SRC"/doc/man/Makefile.in
	]],
		{ SRC = src }
	)
	autotools.configure(src, { "--sysconfdir=/etc", "--mandir=/usr/share/man" })
	autotools.make(src)
end

function package()
	autotools.install(src, { "htmldir=/usr/share/doc/docbook-utils/html" })
	sh.run([[
		cd "$ROOT/usr/bin"
		for doctype in html ps dvi man pdf rtf tex texi txt; do
			ln -s "docbook2$doctype" "db2$doctype"
			ln -s jw.1 "$ROOT/usr/share/man/man1/db2$doctype.1"
		done
		rm db2html
		install -p -m755 "$PKGLUADIR/files/db2html" db2html
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged docbook2man, docbook2html and docbook2txt (through lynx)
	-- convert a DocBook 4.5 page.
	-- jw reads its own files from /usr/share/sgml, so a scratch copy of the
	-- installed SGML tree with the staged docbook-utils files stands in for
	-- it (through a sgml.conf naming it, which a scratch sgmlwhich
	-- reports).
	sh.run(
		[[
		w="$(mktemp -d "$PWD/docbook-utils-test.XXXXXX")"
		cp -rL /usr/share/sgml "$w/sgml"
		cp -rL "$ROOT/usr/share/sgml/docbook/utils-$VER" "$w/sgml/docbook/"
		printf 'SGML_BASE_DIR=%s\nSGML_CATALOGS_DIR=%s\n' "$w/sgml" "$w/etc" > "$w/sgml.conf"
		mkdir "$w/bin" "$w/etc"
		printf '#!/bin/sh\necho %s\n' "$w/sgml.conf" > "$w/bin/sgmlwhich"
		chmod +x "$w/bin/sgmlwhich"
		export PATH="$w/bin:$ROOT/usr/bin:$PATH"
		cd "$w"
		cat > zoi.sgml <<'SGML'
<!DOCTYPE refentry PUBLIC "-//OASIS//DTD DocBook V4.5//EN">
<refentry>
<refmeta><refentrytitle>zoi</refentrytitle><manvolnum>1</manvolnum></refmeta>
<refnamediv><refname>zoi</refname><refpurpose>package manager</refpurpose></refnamediv>
<refsect1><title>Description</title><para>Zoi installs packages on Parlex.</para></refsect1>
</refentry>
SGML
		docbook2man zoi.sgml
		grep -q '^\.TH "ZOI" "1"' zoi.1
		grep -qF 'Zoi installs packages on Parlex.' zoi.1
		mkdir html
		docbook2html -o html zoi.sgml
		grep -rqF 'Zoi installs packages on Parlex.' html
		docbook2txt zoi.sgml
		grep -qF 'Zoi installs packages on Parlex.' zoi.txt
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
