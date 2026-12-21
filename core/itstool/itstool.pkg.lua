local version = ZOI.VERSION or "2.0.7"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball is not signed (Arch Linux builds from the signed git
-- tag instead). The hash matches Gentoo's Manifest.
local sha512 =
	"710c188e518a7eccbf9d31df59692fd6acc79430589a93ef4333f33f74440c311c340614ca74cc43191830567a98024d0981325ccd83a8fd9b75410d9dd91992"

-- As Arch Linux builds it, with its three upstream fixes. The release
-- tarball has no tests (Arch's check runs those of the git tag); test()
-- round-trips a translation with the staged itstool.
metadata({
	name = "itstool",
	repo = "core",
	version = version,
	revision = "3",
	description = "XML to PO and back again",
	website = "https://itstool.org/",
	git = "https://github.com/itstool/itstool",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shaun McCance",
		website = "https://itstool.org/",
	},
	bins = { "itstool" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "itstool" },
		hints = { dnf = "itstool", pacman = "itstool" },
	},
	tags = { "python", "cli", "i18n", "xml" },
	sources = {
		{
			url = "https://files.itstool.org/itstool/itstool-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/libxml2",
					-- configure checks for libxml2's Python module.
					"zoi:@core/libxml2:python",
					"zoi:@core/make",
					-- msgfmt, for test()
					"zoi:@core/gettext",
					"zoi:@core/patch",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/docbook-xml",
			"zoi:@core/libxml2:python",
			"zoi:@core/python",
		},
	},
})

local src = "itstool-" .. version

function prepare()
	-- Arch Linux's upstream fixes: a crash, regular expression quoting, and
	-- untranslated nodes. They change itstool.in, which configure turns
	-- into the itstool script.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.GPL3")
end

function test()
	-- Extract the messages of an XML document, translate them, and merge
	-- the translation back, with the staged itstool and its ITS rules.
	sh.run(
		[[
		it="$ROOT/usr/bin/itstool"
		"$it" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/itstool-test.XXXXXX")"
		cd "$w"
		printf '<doc><title>Hello</title><p>World</p></doc>\n' > doc.xml
		"$it" -o doc.pot doc.xml
		grep -qx 'msgid "Hello"' doc.pot
		grep -qx 'msgid "World"' doc.pot
		printf 'msgid ""\nmsgstr "Content-Type: text/plain; charset=UTF-8\\n"\n\nmsgid "Hello"\nmsgstr "Hallo"\n\nmsgid "World"\nmsgstr "Welt"\n' > de.po
		msgfmt -o de.mo de.po
		"$it" -m de.mo -o out.xml doc.xml
		grep -q '<title>Hallo</title>' out.xml
		grep -q '<p>Welt</p>' out.xml
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
