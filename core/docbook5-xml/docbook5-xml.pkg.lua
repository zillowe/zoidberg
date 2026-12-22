local version = ZOI.VERSION or "5.1"
local sh = REQUIRE("sh")
-- DocBook 5.0 and 5.1 schemas (DTD, RELAX NG, Schematron, W3C XML Schema),
-- as Arch Linux ships them. OASIS does not sign them; the hashes match
-- Arch Linux's PKGBUILD and Fedora's sources file.
local zips = {
	{ "docbook-5.0.zip", "https://archive.docbook.org/xml/5.0/docbook-5.0.zip", "a245796881762cf001f0d32b7c87315cba0454750d6b4178e4546357e320e2ab602d84c08a7e44329f406a8d32340605671c351e87c0b9097582ebf6d10fede4" },
	{ "docbook-v5.1-os.zip", "https://archive.docbook.org/xml/5.1/docbook-v5.1-os.zip", "b55f8eda4dcff9d4ebd31876bc33c244ef3884afc167da1425531266963ba64000fbe619ec7c049ae65c0aab864a5a7228caef08b53f546e2686296d97190873" },
}

-- The zips are unpacked by prepare().
local docbook_sources = {}
for _, z in ipairs(zips) do
	table.insert(docbook_sources, { url = z[2], name = z[1], sha512 = z[3], extract = false })
end

metadata({
	name = "docbook5-xml",
	repo = "core",
	version = version,
	revision = "1",
	description = "A complete rewrite of the well-known DocBook 4 XML schema (DTD, Relax NG, W3C schema) for Docbook 5.X",
	website = "https://docbook.org/schemas/5x",
	license = "LicenseRef-docbook5-xml",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OASIS DocBook Technical Committee",
		website = "https://docbook.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "db4-entities.pl" },
		hints = { dnf = "docbook5-schemas", pacman = "docbook5-xml" },
	},
	tags = { "data", "documentation", "xml" },
	sources = docbook_sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/libxml2",
					"zoi:@core/unzip",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/libxml2",
		},
		optional = {
			"zoi:@core/perl:for the DocBook 4 upgrade tools",
		},
	},
})

-- As Arch Linux's docbook5-xml.install: the system catalog delegates each
-- schema type to the package's catalog for it.
local register = [[
[ -e /etc/xml/catalog ] || xmlcatalog --noout --create /etc/xml/catalog
for v in 5.0 5.1; do
	d="file:///usr/share/xml/docbook/schema"
	xmlcatalog --noout --add delegatePublic "-//OASIS//DTD DocBook XML $v//EN" "$d/dtd/$v/catalog.xml" /etc/xml/catalog
	xmlcatalog --noout --add delegateSystem "http://docbook.org/xml/$v/dtd/" "$d/dtd/$v/catalog.xml" /etc/xml/catalog
	for t in dtd rng sch xsd; do
		xmlcatalog --noout --add delegateURI "http://docbook.org/xml/$v/$t/" "$d/$t/$v/catalog.xml" /etc/xml/catalog
	done
done
]]
local unregister = [[
if [ -e /etc/xml/catalog ]; then
	for v in 5.0 5.1; do
		for t in dtd rng sch xsd; do
			xmlcatalog --noout --del "file:///usr/share/xml/docbook/schema/$t/$v/catalog.xml" /etc/xml/catalog
		done
	done
fi
]]

hooks({
	post_install = { register },
	post_upgrade = { register },
	pre_remove = { unregister },
})

function prepare()
	for _, z in ipairs(zips) do
		cmd([[unzip -q -o "$ZIP"]], { check = true, env = { ZIP = z[1] } })
	end
end

function build()
	-- The catalogs, as Arch Linux builds them: /etc/xml/docbook-5.x.xml map
	-- the schemas' public and system identifiers and URIs to the installed
	-- files, and each 5.0 schema directory gets its own catalog.xml for the
	-- system catalog's delegates. (Arch Linux's loop for the 5.1 directory
	-- catalogs adds no entries to them; they are created empty, as there.)
	cmd(
		[[
		share=/usr/share/xml/docbook/schema
		add() { xmlcatalog --noout --add "$1" "$2" "$3" "$4"; }
		for v in 5.0 5.1; do
			cat="$PWD/docbook-$v.xml"
			xmlcatalog --create --noout "$cat"
			for base in http://www.oasis-open.org/docbook/xml http://docbook.org/xml; do
				if [ "$v" = 5.0 ]; then
					add system "$base/$v/dtd/docbook.dtd" "file://$share/dtd/$v/docbook.dtd" "$cat"
					for f in docbook.xsd docbookxi.xsd xi.xsd xlink.xsd xml.xsd; do
						add uri "$base/$v/xsd/$f" "file://$share/xsd/$v/$f" "$cat"
					done
				fi
				for f in docbook.rng docbookxi.rng; do
					add uri "$base/$v/rng/$f" "file://$share/rng/$v/$f" "$cat"
				done
				for f in docbook.rnc docbookxi.rnc; do
					add uri "$base/$v/rnc/$f" "file://$share/rng/$v/$f" "$cat"
					add uri "$base/$v/rng/$f" "file://$share/rng/$v/$f" "$cat"
				done
				add uri "$base/$v/sch/docbook.sch" "file://$share/sch/$v/docbook.sch" "$cat"
			done
			if [ "$v" = 5.0 ]; then
				add public "-//OASIS//DTD DocBook XML $v//EN" "file://$share/dtd/$v/docbook.dtd" "$cat"
			fi
		done

		cd docbook-5.0
		for s in dtd rng sch xsd; do
			c="$s/catalog.xml"
			xmlcatalog --noout --create "$c"
			for base in http://docbook.org/xml/5.0 http://www.oasis-open.org/docbook/xml/5.0; do
				case $s in
					dtd)
						add system "$base/dtd/docbook.dtd" docbook.dtd "$c"
						;;
					sch)
						add uri "$base/sch/docbook.sch" docbook.sch "$c"
						;;
					rng)
						for f in docbook.rng docbookxi.rng docbook.rnc docbookxi.rnc; do
							add uri "$base/rng/$f" "$f" "$c"
						done
						;;
					xsd)
						for f in docbook.xsd docbookxi.xsd xlink.xsd xml.xsd; do
							add uri "$base/xsd/$f" "$f" "$c"
						done
						;;
				esac
			done
			if [ "$s" = dtd ]; then
				add public "-//OASIS//DTD DocBook XML 5.0//EN" docbook.dtd "$c"
			fi
		done
		cd ../schemas
		for s in rng sch; do
			xmlcatalog --noout --create "$s/catalog.xml"
		done
	]],
		{ check = true }
	)
end

function package()
	cmd(
		[[
		dir="$ROOT/usr/share/xml/docbook"
		for type in dtd rng sch xsd; do
			install -D -m644 -t "$dir/schema/$type/5.0" docbook-5.0/"$type"/*
		done
		for type in rng sch; do
			install -D -m644 -t "$dir/schema/$type/5.1" schemas/"$type"/*
		done
		install -D -m755 -t "$ROOT/usr/bin" tools/db4-entities.pl
		install -D -m644 -t "$dir/stylesheet/docbook5" tools/db4-upgrade.xsl
		install -D -m644 -t "$ROOT/etc/xml" docbook-5.0.xml docbook-5.1.xml
	]],
		{ check = true }
	)
	zlicense("${pkgluadir}/files/LICENSE")
end

function test()
	-- A DocBook 5 document validates against the staged RELAX NG schema,
	-- which the staged catalog maps from the schema's URI.
	sh.run([[
		rng="$ROOT/usr/share/xml/docbook/schema/rng/5.0/docbook.rng"
		test -f "$rng"
		xmlcatalog "$ROOT/usr/share/xml/docbook/schema/rng/5.0/catalog.xml" \
			http://docbook.org/xml/5.0/rng/docbookxi.rng | grep -q docbookxi.rng
		cat > docbook5-test.xml <<'XML'
<?xml version="1.0"?>
<article xmlns="http://docbook.org/ns/docbook" version="5.0">
  <title>Zoi</title>
  <para>A paragraph.</para>
</article>
XML
		xmllint --nonet --noout --relaxng "$rng" docbook5-test.xml
	]])
	return true
end
