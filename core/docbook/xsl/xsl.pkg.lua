local version = ZOI.VERSION or "1.79.2"
local sh = REQUIRE("sh")
-- The namespaced and the non-namespaced stylesheets, as Arch Linux ships
-- them. Upstream does not sign them; the hashes match Alpine Linux's
-- APKBUILD, and their sha256 Arch Linux's PKGBUILD.
local tarballs = {
	["docbook-xsl"] = "cd375e7a2339bcd9d24936b370c4371b351cab7c8a79044e785d0300dab75bed5a5c9b9076d4fba32d39b22535edfc6f449a7b1086139ad8bf54eab844b9434e",
	["docbook-xsl-nons"] = "8764c4176abd9662f9005e7d76b1cfcceb18882404c11256a8c19bf3b44cbe4e5ff9c73b1902c4d6611708cc9ae483fe21e6185a19a3b9aeb2abcb9c19e73862",
}

local docbook_sources = {}
for name, sha512 in pairs(tarballs) do
	table.insert(docbook_sources, {
		url = "https://github.com/docbook/xslt10-stylesheets/releases/download/release%2F"
			.. version
			.. "/"
			.. name
			.. "-"
			.. version
			.. ".tar.gz",
		sha512 = sha512,
	})
end
table.sort(docbook_sources, function(a, b)
	return a.url < b.url
end)

metadata({
	name = "xsl",
	repo = "core/docbook",
	version = version,
	revision = "1",
	description = "XML stylesheets for Docbook-xml transformations",
	website = "https://docbook.org/",
	license = "LicenseRef-docbook-XSL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The DocBook Project",
		website = "https://github.com/docbook/xslt10-stylesheets",
	},
	replaces = { "@core/docbook-xsl<=1.79.2" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "data", "documentation", "xml", "xslt" },
	sources = docbook_sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/patch",
					-- test() runs a stylesheet with xsltproc
					"zoi:@core/libxslt",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/docbook/xml",
			"zoi:@core/libxml2",
			"zoi:@core/libxslt",
		},
	},
})

-- As Arch Linux's docbook-xsl.install: the system catalog maps the
-- stylesheets' URLs, for this version and "current", to the installed
-- copies. Adding an entry that exists updates it, so upgrades re-point them.
-- With "file://", which the entries of @core/docbook-xsl (this package's old
-- name) lack: its pre_remove deletes those after this package has registered
-- its own.
local uri = "file:///usr/share/xml/docbook/xsl-stylesheets-" .. version
local register = [[
[ -e /etc/xml/catalog ] || xmlcatalog --noout --create /etc/xml/catalog
for ver in ]] .. version .. [[ current; do
	for kind in rewriteSystem rewriteURI; do
		xmlcatalog --noout --add "$kind" "http://cdn.docbook.org/release/xsl/$ver" "]] .. uri .. [[" /etc/xml/catalog
		xmlcatalog --noout --add "$kind" "http://cdn.docbook.org/release/xsl-nons/$ver" "]] .. uri .. [[-nons" /etc/xml/catalog
		xmlcatalog --noout --add "$kind" "http://docbook.sourceforge.net/release/xsl-ns/$ver" "]] .. uri .. [[" /etc/xml/catalog
		xmlcatalog --noout --add "$kind" "http://docbook.sourceforge.net/release/xsl/$ver" "]] .. uri .. [[-nons" /etc/xml/catalog
	done
done
]]
local unregister = [[
if [ -e /etc/xml/catalog ]; then
	xmlcatalog --noout --del "]] .. uri .. [[" /etc/xml/catalog
	xmlcatalog --noout --del "]] .. uri .. [[-nons" /etc/xml/catalog
fi
]]

hooks({
	post_install = { register },
	post_upgrade = { register },
	pre_remove = { unregister },
})

function prepare()
	for name in pairs(tarballs) do
		cmd(
			[[
			cd "$NAME-$VER"
			patch -Np2 -i "$PKGLUADIR/patches/0001-non-recursive-string-subst.patch"
		]],
			{ check = true, env = { VER = version, NAME = name } }
		)
	end
end

function package()
	cmd(
		[[
		for ns in -nons ''; do
			root="$ROOT/usr/share/xml/docbook/xsl-stylesheets-$VER$ns"
			src="docbook-xsl$ns-$VER"
			install -Dt "$root" -m644 "$src"/VERSION "$src"/VERSION.xsl
			for fn in assembly common eclipse epub epub3 fo highlighting html \
				htmlhelp javahelp lib manpages params profiling roundtrip template \
				website xhtml xhtml-1_1 xhtml5; do
				for f in "$src/$fn"/*.xml "$src/$fn"/*.xsl "$src/$fn"/*.dtd "$src/$fn"/*.ent; do
					[ -e "$f" ] || continue
					install -Dt "$root/$fn" -m644 "$f"
				done
			done
			ln -s "xsl-stylesheets-$VER$ns" "$ROOT/usr/share/xml/docbook/xsl-stylesheets$ns"
		done
	]],
		{ check = true, env = { VER = version } }
	)
	zlicense("docbook-xsl-" .. version .. "/COPYING")
end

function test()
	-- The staged manual-page stylesheet (the non-namespaced one, for a
	-- DocBook 4 document) turns a reference entry into a manual page,
	-- without the network.
	sh.run(
		[[
		xsl="$ROOT/usr/share/xml/docbook/xsl-stylesheets-$VER"
		test -f "$xsl/manpages/docbook.xsl"
		w="$(mktemp -d "$PWD/docbook-xsl-test.XXXXXX")"
		cat > "$w/zoi.xml" <<'XML'
<?xml version="1.0"?>
<refentry id="zoi">
  <refmeta><refentrytitle>zoi-test</refentrytitle><manvolnum>1</manvolnum></refmeta>
  <refnamediv><refname>zoi-test</refname><refpurpose>check the stylesheets</refpurpose></refnamediv>
  <refsect1><title>Description</title><para>Zoi checks its stylesheets.</para></refsect1>
</refentry>
XML
		xsltproc --nonet -o "$w/" "$xsl-nons/manpages/docbook.xsl" "$w/zoi.xml"
		grep -q '^\.TH "ZOI\\-TEST" "1"' "$w/zoi-test.1"
		grep -q 'Zoi checks its stylesheets' "$w/zoi-test.1"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
