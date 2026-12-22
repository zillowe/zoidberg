local version = ZOI.VERSION or "1.5.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"a7dcc246ba7f58969ecd6d107c7b82dede811e65f375b7aa3e683621f2c6ff3e7dccefdd79098fcadad6cca8bb94c2933c63f4701be2c002f9a56f1bbe6b047e"
-- The release (2005) is not signed. The hash matches Alpine Linux's
-- APKBUILD (sha512); its sha256 Arch Linux's PKGBUILD.

-- As Arch Linux builds it (the build system regenerated, no NLS, HTTP
-- support, /etc/sgml/catalog as the default catalog, the manual pages made
-- with xmlto, the nsgmls, sgmlnorm, spam, spcat, spent and sgml2xml names
-- as links to the o-prefixed programs). Upstream's tests run with Alpine
-- Linux's two patches (the ones upstream lists as failing are left out,
-- and the test scripts run under current automake); Arch Linux runs them
-- and ignores the result.

metadata({
	name = "opensp",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library and a set of tools for validating, parsing and manipulating SGML and XML documents",
	website = "https://openjade.sourceforge.net/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "James Clark and the OpenJade team",
		website = "https://openjade.sourceforge.net/",
	},
	bins = {
		"nsgmls",
		"onsgmls",
		"osgmlnorm",
		"ospam",
		"ospcat",
		"ospent",
		"osx",
		"sgml2xml",
		"sgmlnorm",
		"spam",
		"spcat",
		"spent",
	},
	provides = { "libosp.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libosp.so.5" },
		hints = { dnf = "opensp", pacman = "opensp", apt = "opensp" },
	},
	tags = { "c++", "library", "cli", "sgml", "xml" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/openjade/opensp/"
				.. version
				.. "/OpenSP-"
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gzip",
					"zoi:@core/libtool",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
					"zoi:@core/xmlto",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/sgml-common",
		},
	},
})

local src = "OpenSP-" .. version

function prepare()
	sh.run(
		[[
		for p in 0001-skip-failing-tests.patch 0002-fix-tests-environment.patch; do
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p"
		done
		cd "$SRC"
		autoreconf -fvi
	]],
		{ SRC = src }
	)
end

function build()
	autotools.configure(src, {
		"--mandir=/usr/share/man",
		"--disable-nls",
		"--enable-http",
		"--enable-default-catalog=/etc/sgml/catalog",
		"--enable-default-search-path=/usr/share/sgml:/usr/share/xml",
		"--enable-xml-messages",
	})
	-- The manual pages' sources name DocBook XML 4.1.2 by path; Zoidberg's
	-- docbook-xml has 4.5 (Arch Linux points them at its own copy too).
	sh.run(
		[[sed -i 's|/usr/share/sgml/docbook/xml-dtd-4.1.2/docbookx.dtd|/usr/share/xml/docbook/xml-dtd-4.5/docbookx.dtd|' "$SRC"/docsrc/*.xml]],
		{ SRC = src }
	)
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -rf "$ROOT/usr/share/doc"
		cd "$ROOT/usr/bin"
		for file in nsgmls sgmlnorm spam spcat spent sx; do
			ln -s "o$file" "$file"
			echo ".so man1/o$file.1" > "$ROOT/usr/share/man/man1/$file.1"
		done
		mv sx sgml2xml
		mv "$ROOT/usr/share/man/man1/sx.1" "$ROOT/usr/share/man/man1/sgml2xml.1"
		ln -s libosp.so "$ROOT/usr/lib/libsp.so"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (see above); then the staged onsgmls validates a
	-- document against an internal DTD and rejects an invalid one.
	autotools.check(src)
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		w="$(mktemp -d "$PWD/opensp-test.XXXXXX")"
		cd "$w"
		cat > ok.sgml <<'SGML'
<!DOCTYPE doc [
<!ELEMENT doc - - (title, para+)>
<!ELEMENT (title|para) - O (#PCDATA)>
]>
<doc><title>Zoi<para>Parlex</doc>
SGML
		"$ROOT/usr/bin/onsgmls" ok.sgml | grep -qx -- '-Parlex'
		sed 's/<para>Parlex//' ok.sgml > bad.sgml
		if "$ROOT/usr/bin/onsgmls" -s bad.sgml 2>err; then
			exit 1
		fi
		grep -q 'not finished' err
		"$ROOT/usr/bin/nsgmls" -s ok.sgml
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
