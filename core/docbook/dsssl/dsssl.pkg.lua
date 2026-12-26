local version = ZOI.VERSION or "1.79"
local sh = REQUIRE("sh")
local sha256 = "2f329e120bee9ef42fbdd74ddd60e05e49786c5a7953a0ff4c680ae6bdf0e2bc"
-- The release (2004) is not signed. The sha256 is the one in Arch Linux's
-- PKGBUILD.

-- As Arch Linux packages it: the DSSSL style sheets for DocBook (HTML and
-- print) under /usr/share/sgml/docbook/dsssl-stylesheets-<version>, with
-- Fedora's install Makefile (files/Makefile, from Arch Linux), and
-- collateindex.pl. The README is the license, as Arch Linux ships it.
-- Arch's install script registers the catalog in /etc/sgml; that is not
-- done (see sgml-common).

metadata({
	name = "dsssl",
	repo = "core/docbook",
	version = version,
	revision = "1",
	description = "DSSSL Stylesheets for DocBook",
	website = "https://docbook.sourceforge.net/",
	license = "LicenseRef-docbook-dsssl",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Norman Walsh and the DocBook Open Repository team",
		website = "https://docbook.sourceforge.net/",
	},
	bins = { "collateindex.pl" },
	replaces = { "@core/docbook-dsssl<=1.79" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "docbook-style-dsssl", pacman = "docbook-dsssl", apt = "docbook-dsssl" },
	},
	tags = { "sgml", "docbook", "dsssl", "documentation" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/docbook/docbook-dsssl/"
				.. version
				.. "/docbook-dsssl-"
				.. version
				.. ".tar.bz2",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/bzip2",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/sgml-common",
		},
	},
	test = {
		required = {
			"zoi:@core/docbook/sgml",
			"zoi:@core/openjade",
			"zoi:@core/opensp",
		},
	},
})

local src = "docbook-dsssl-" .. version

function prepare()
	sh.run([[cp "$PKGLUADIR/files/Makefile" "$SRC/Makefile"]], { SRC = src })
end

function package()
	-- The Makefile uses bash's brace expansion.
	sh.run(
		[[
		make -C "$SRC" -j1 SHELL=/bin/bash install \
			BINDIR="$ROOT/usr/bin" \
			DESTDIR="$ROOT/usr/share/sgml/docbook/dsssl-stylesheets-$VER" \
			MANDIR="$ROOT/usr/share/man"
		ln -s "dsssl-stylesheets-$VER" "$ROOT/usr/share/sgml/docbook/dsssl-stylesheets"
	]],
		{ SRC = src, VER = version }
	)
	zlicense(src .. "/README", "COPYING")
end

function test()
	-- openjade renders a DocBook 4.5 article to HTML with the staged HTML
	-- style sheet (found through its catalog).
	sh.run(
		[[
		d="$ROOT/usr/share/sgml/docbook/dsssl-stylesheets-$VER"
		test -f "$d/catalog"
		export SGML_CATALOG_FILES="$d/catalog:$(find /usr/share/sgml -name catalog | tr '\n' ':')"
		w="$(mktemp -d "$PWD/docbook-dsssl-test.XXXXXX")"
		cd "$w"
		cat > doc.sgml <<'SGML'
<!DOCTYPE article PUBLIC "-//OASIS//DTD DocBook V4.5//EN">
<article><title>Zoi</title><para>Hello from Parlex.</para></article>
SGML
		openjade -t sgml -V nochunks -d "$d/html/docbook.dsl" doc.sgml > doc.html
		grep -qF 'Hello from Parlex.' doc.html
		grep -qi '<title' doc.html
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
