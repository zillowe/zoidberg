local version = ZOI.VERSION or "3.1"
local sh = REQUIRE("sh")
local sha256 = "20261d2771b9a052abfa3d8fab1aa62be05791a010281c566f9073bf0e644538"
-- OASIS publishes the DTDs unsigned. The sha256 is the one in Arch Linux's
-- PKGBUILD.

-- As Arch Linux's docbook-sgml31: the legacy DocBook 3.1 SGML DTD (which
-- docbook-utils' style sheets default to) and its catalog under
-- /usr/share/sgml/docbook-sgml-3.1, the catalog without its ISO entity
-- entries (sgml-common's entity catalog has them) and with its DTDDECL
-- made the catalog's SGMLDECL. The zip has no license file;
-- files/LICENSE.DocBook is the notice Arch Linux ships. Arch's install
-- script registers the catalog in /etc/sgml; that is not done (see
-- sgml-common).

metadata({
	name = "sgml31",
	repo = "core/docbook",
	version = version,
	revision = "1",
	description = "Legacy DocBook 3.1 SGML document type definitions",
	website = "https://www.docbook.org/sgml/",
	license = "LicenseRef-DocBook",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OASIS DocBook Technical Committee",
		website = "https://www.docbook.org/",
	},
	replaces = { "@core/docbook-sgml31<=3.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "docbook-dtds", pacman = "docbook-sgml31" },
	},
	tags = { "sgml", "docbook", "documentation" },
	sources = {
		{
			url = {
				"https://archive.docbook.org/sgml/" .. version .. "/docbk" .. (version:gsub("%.", "")) .. ".zip",
				"https://www.oasis-open.org/docbook/sgml/" .. version .. "/docbk" .. (version:gsub("%.", "")) .. ".zip",
			},
			sha256 = sha256,
			extract = "docbook-" .. version,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/sed",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/sgml-common",
		},
	},
	test = {
		required = {
			"zoi:@core/opensp",
		},
	},
})

local src = "docbook-" .. version

function build()
	sh.run(
		[[
		cd "$SRC"
		sed -i -e '/ISO 8879/d' \
			-e 's|DTDDECL "-//OASIS//DTD DocBook V3.1//EN"|SGMLDECL|g' \
			docbook.cat
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		d="$ROOT/usr/share/sgml/docbook-sgml-$VER"
		install -dm755 "$d"
		install -m644 "$SRC/docbook.cat" "$d/catalog"
		install -m644 "$SRC"/*.dtd "$SRC"/*.mod "$SRC"/*.dcl "$d"
	]],
		{ SRC = src, VER = version }
	)
	zlicense("${pkgluadir}/files/LICENSE.DocBook")
end

function test()
	-- onsgmls validates a DocBook 3.1 article with the staged catalog and
	-- sgml-common's entity sets; an invalid one fails.
	sh.run(
		[[
		export SGML_CATALOG_FILES="$ROOT/usr/share/sgml/docbook-sgml-$VER/catalog:/usr/share/sgml/sgml-iso-entities-8879.1986/catalog"
		w="$(mktemp -d "$PWD/docbook-sgml31-test.XXXXXX")"
		cd "$w"
		cat > ok.sgml <<'SGML'
<!DOCTYPE article PUBLIC "-//OASIS//DTD DocBook V3.1//EN">
<article><title>Zoi</title><para>Parlex &mdash; &eacute;t&eacute;</para></article>
SGML
		onsgmls -s ok.sgml
		sed 's/<para>/<bogus>/; s/<\/para>/<\/bogus>/' ok.sgml > bad.sgml
		if onsgmls -s bad.sgml 2>/dev/null; then
			exit 1
		fi
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
