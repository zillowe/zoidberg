local version = ZOI.VERSION or "0.4"
local sh = REQUIRE("sh")
-- The SourceForge release tarball, as Arch Linux downloads it. Upstream
-- signs nothing; the hash is the one in Arch Linux's PKGBUILD (sha512sums).
local sha512 =
	"347722731e2101ecd0619f88f4efdbca534810c96977a1281af685e8a61f4c1a826a71a9f0e3af43cc899936640787366a78077f36d23a9efcfeb789dbcfae22"

-- Two Perl scripts converting XML manual page sources to groff (xmltoman)
-- and HTML (xmlmantohtml), as Arch Linux packages them. Avahi's manual pages
-- are written in this format.

metadata({
	name = "xmltoman",
	repo = "main",
	version = version,
	revision = "1",
	description = "Convert XML to manual pages in groff format or HTML",
	website = "https://sourceforge.net/projects/xmltoman/",
	git = "https://git.code.sf.net/p/xmltoman/code",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Oliver Kurth and Lennart Poettering",
		website = "https://sourceforge.net/projects/xmltoman/",
	},
	bins = { "xmltoman", "xmlmantohtml" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "cli", "documentation", "man" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/xmltoman/xmltoman/xmltoman-"
				.. version
				.. ".tar.gz/xmltoman-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/xml-parser",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/xml-parser",
		},
	},
})

local src = "xmltoman-" .. version

function build()
	sh.run([[make -C "$SRC" PREFIX=/usr]], { SRC = src })
end

function package()
	sh.run([[make -C "$SRC" PREFIX=/usr DESTDIR="$ROOT" install]], { SRC = src })
	zlicense(src .. "/COPYING")
end

function test()
	-- Converts a small manual page source.
	sh.run([[
		cat > zoi-test.1.xml <<-'XML'
		<?xml version="1.0"?>
		<manpage name="zoi-test" section="1" desc="a test page">
		  <synopsis><cmd>zoi-test</cmd></synopsis>
		  <description><p>Converted by xmltoman.</p></description>
		</manpage>
		XML
		"$ROOT/usr/bin/xmltoman" zoi-test.1.xml | grep -q '^\.TH'
		"$ROOT/usr/bin/xmlmantohtml" zoi-test.1.xml | grep -q 'Converted by xmltoman'
	]])
	return true
end
