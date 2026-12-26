local version = ZOI.VERSION or "4.5"
local sh = REQUIRE("sh")
-- Every DocBook XML 4.x DTD from 4.1.2 to this version, as Arch Linux ships
-- them. OASIS does not sign them; the hashes match Arch Linux's PKGBUILD.
local zips = {
	{ "4.1.2", "docbkx412.zip", "f700591a671694ca0ac51f5b5b7e825df5c0b3604b20baa6afd3aaafa7ce99470ca1c261781b105b42bfa5485c23217cf3db821b3fcf2ebdae9df07bb8ae4063" },
	{ "4.2", "docbook-xml-4.2.zip", "0c836346130d1e8f4e26e00959f6b4fd2c3c11269ba5cbf11cdc904724e189606f431c99cd5ab188877daa0eb44c58d0bc30556df3b51df480396818d61c4e0a" },
	{ "4.3", "docbook-xml-4.3.zip", "f5090fb74884bae3d4fac8a3c5060bffff5d6a74272de183c181a7642e4b91f4ed32ad028537d198010782c3d98575ce679672f76a9749ed124432195886a7cb" },
	{ "4.4", "docbook-xml-4.4.zip", "7df5af4df24e4618b09814e4e20c147c722962531f03a40c28cd60f1db16b4c330420adf96adb7d66ed6eda84046ee91b467fd6f6fbfac2201537e2080735d76" },
	{ "4.5", "docbook-xml-4.5.zip", "1ee282fe86c9282610ee72c0e1d1acfc03f1afb9dc67166f438f2703109046479edb6329313ecb2949db27993077e077d111501c10b8769ebb20719eb6213d27" },
}

-- The zips are unpacked by prepare(), each into its own directory.
local docbook_sources = {}
for _, z in ipairs(zips) do
	table.insert(docbook_sources, {
		url = "https://archive.docbook.org/xml/" .. z[1] .. "/" .. z[2],
		sha512 = z[3],
		extract = false,
	})
end

metadata({
	name = "xml",
	repo = "core/docbook",
	version = version,
	revision = "1",
	description = "A widely used XML scheme for writing documentation and help",
	website = "https://www.oasis-open.org/docbook/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OASIS DocBook Technical Committee",
		website = "https://docbook.org/",
	},
	replaces = { "@core/docbook-xml<=4.5" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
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
	},
})

-- As Arch Linux's docbook-xml.install: the system catalog delegates DocBook
-- XML lookups to this package's catalog.
-- Without "file://", which the entries of @core/docbook-xml (this package's
-- old name) have: its pre_remove deletes those after this package has
-- registered its own.
local register = [[
[ -e /etc/xml/catalog ] || xmlcatalog --noout --create /etc/xml/catalog
xmlcatalog --noout --add delegatePublic "-//OASIS//ENTITIES DocBook XML" /etc/xml/docbook-xml /etc/xml/catalog
xmlcatalog --noout --add delegatePublic "-//OASIS//DTD DocBook XML" /etc/xml/docbook-xml /etc/xml/catalog
xmlcatalog --noout --add delegateSystem "http://www.oasis-open.org/docbook/" /etc/xml/docbook-xml /etc/xml/catalog
xmlcatalog --noout --add delegateURI "http://www.oasis-open.org/docbook/" /etc/xml/docbook-xml /etc/xml/catalog
]]
local unregister = [[
[ ! -e /etc/xml/catalog ] || xmlcatalog --noout --del /etc/xml/docbook-xml /etc/xml/catalog
]]

hooks({
	post_install = { register },
	post_upgrade = { unregister, register },
	pre_remove = { unregister },
})

function prepare()
	for _, z in ipairs(zips) do
		cmd(
			[[
			mkdir -p "docbook-xml-$DTD"
			unzip -q -o "$ZIP" -d "docbook-xml-$DTD"
		]],
			{ check = true, env = { DTD = z[1], ZIP = z[2] } }
		)
	end
end

function package()
	-- The DTDs, and the package catalog (/etc/xml/docbook-xml) that maps
	-- their public and system identifiers to them, as Arch Linux builds it.
	local versions = {}
	for _, z in ipairs(zips) do
		table.insert(versions, z[1])
	end
	cmd(
		[[
		cat="$ROOT/etc/xml/docbook-xml"
		mkdir -p "$ROOT/etc/xml"
		xmlcatalog --noout --create "$cat"
		add() { xmlcatalog --noout --add "$1" "$2" "$3" "$cat"; }
		for ver in $VERSIONS; do
			dest="$ROOT/usr/share/xml/docbook/xml-dtd-$ver"
			mkdir -p "$dest"
			(cd "docbook-xml-$ver" && cp -dr docbook.cat *.dtd ent/ *.mod "$dest")
			url="http://www.oasis-open.org/docbook/xml/$ver"
			xml=
			[ "$ver" = 4.1.2 ] && xml=" XML"
			add public "-//OASIS//DTD DocBook XML V$ver//EN" "$url/docbookx.dtd"
			add public "-//OASIS//DTD DocBook$xml CALS Table Model V$ver//EN" "$url/calstblx.dtd"
			add public "-//OASIS//DTD XML Exchange Table Model 19990315//EN" "$url/soextblx.dtd"
			add public "-//OASIS//ELEMENTS DocBook$xml Information Pool V$ver//EN" "$url/dbpoolx.mod"
			add public "-//OASIS//ELEMENTS DocBook$xml Document Hierarchy V$ver//EN" "$url/dbhierx.mod"
			add public "-//OASIS//ENTITIES DocBook$xml Additional General Entities V$ver//EN" "$url/dbgenent.mod"
			add public "-//OASIS//ENTITIES DocBook$xml Notations V$ver//EN" "$url/dbnotnx.mod"
			add public "-//OASIS//ENTITIES DocBook$xml Character Entities V$ver//EN" "$url/dbcentx.mod"
			case "$ver" in
				4.4 | 4.5)
					add public "-//OASIS//ELEMENTS DocBook XML HTML Tables V$ver//EN" "$url/htmltblx.mod"
					;;
			esac
			add rewriteSystem "$url" "/usr/share/xml/docbook/xml-dtd-$ver"
			add rewriteURI "$url" "/usr/share/xml/docbook/xml-dtd-$ver"
		done
		find "$ROOT" -type f -exec chmod a-x {} +
		chmod -R u=rwX,go=rX "$ROOT"
	]],
		{ check = true, env = { VERSIONS = table.concat(versions, " ") } }
	)
	zlicense("${pkgluadir}/files/LICENSE")
end

function test()
	-- A DocBook 4.5 document validates against the staged DTD, found
	-- through the staged catalog (its paths pointed at the staged root),
	-- without the network.
	sh.run([[
		test -f "$ROOT/usr/share/xml/docbook/xml-dtd-4.5/docbookx.dtd"
		w="$(mktemp -d "$PWD/docbook-test.XXXXXX")"
		sed "s|\"/usr/share/|\"$ROOT/usr/share/|g" "$ROOT/etc/xml/docbook-xml" > "$w/catalog"
		cat > "$w/doc.xml" <<'XML'
<?xml version="1.0"?>
<!DOCTYPE article PUBLIC "-//OASIS//DTD DocBook XML V4.5//EN"
  "http://www.oasis-open.org/docbook/xml/4.5/docbookx.dtd">
<article><title>Zoi</title><para>A paragraph.</para></article>
XML
		XML_CATALOG_FILES="$w/catalog" xmllint --nonet --noout --valid "$w/doc.xml"
		rm -rf "$w"
	]])
	return true
end
