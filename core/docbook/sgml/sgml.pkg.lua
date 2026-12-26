local version = ZOI.VERSION or "4.5"
local sh = REQUIRE("sh")
local sha256 = "8043e514e80c6c19cb146b5d37937d1305bf3abf9b0097c36df7f70f611cdf43"
-- OASIS publishes the DTDs unsigned. The sha256 is the one in Arch Linux's
-- PKGBUILD.

-- As Arch Linux packages it: the DocBook 4.5 SGML DTD and its catalog under
-- /usr/share/sgml/docbook-sgml-4.5, the catalog without its ISO entity
-- entries (sgml-common's entity catalog has them) and with the 4.0 to 4.4
-- public identifiers mapped to this DTD. The zip has no license file;
-- files/LICENSE.DocBook is the notice Arch Linux ships. Arch's install
-- script registers the catalog in /etc/sgml; that is not done (see
-- sgml-common).

metadata({
	name = "sgml",
	repo = "core/docbook",
	version = version,
	revision = "1",
	description = "Document type definitions for verification of SGML data files against the DocBook rule set",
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
	replaces = { "@core/docbook-sgml<=4.5" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "docbook-dtds", pacman = "docbook-sgml", apt = "docbook" },
	},
	tags = { "sgml", "docbook", "documentation" },
	sources = {
		{
			url = {
				"https://archive.docbook.org/sgml/" .. version .. "/docbook-" .. version .. ".zip",
				"https://www.oasis-open.org/docbook/sgml/" .. version .. "/docbook-" .. version .. ".zip",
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
		sed -i -e '/ISO 8879/d' -e '/gml/d' docbook.cat
		cat >> docbook.cat <<'EOF'

  -- Begin Single Major Version catalog changes --

PUBLIC "-//OASIS//DTD DocBook V4.4//EN" "docbook.dtd"
PUBLIC "-//OASIS//DTD DocBook V4.3//EN" "docbook.dtd"
PUBLIC "-//OASIS//DTD DocBook V4.2//EN" "docbook.dtd"
PUBLIC "-//OASIS//DTD DocBook V4.1//EN" "docbook.dtd"
PUBLIC "-//OASIS//DTD DocBook V4.0//EN" "docbook.dtd"

  -- End Single Major Version catalog changes --

EOF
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
	-- onsgmls validates a DocBook 4.5 article, and one that declares 4.2,
	-- with the staged catalog and sgml-common's entity sets; an invalid
	-- one fails.
	sh.run(
		[[
		export SGML_CATALOG_FILES="$ROOT/usr/share/sgml/docbook-sgml-$VER/catalog:/usr/share/sgml/sgml-iso-entities-8879.1986/catalog"
		w="$(mktemp -d "$PWD/docbook-sgml-test.XXXXXX")"
		cd "$w"
		cat > ok.sgml <<'SGML'
<!DOCTYPE article PUBLIC "-//OASIS//DTD DocBook V4.5//EN">
<article><title>Zoi</title><para>Parlex &mdash; &eacute;t&eacute;</para></article>
SGML
		onsgmls -s ok.sgml
		sed 's/V4.5/V4.2/' ok.sgml > old.sgml
		onsgmls -s old.sgml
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
