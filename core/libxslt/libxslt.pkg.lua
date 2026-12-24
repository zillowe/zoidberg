local version = ZOI.VERSION or "1.1.45"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME releases are not signed. The hash matches Gentoo's Manifest.
local sha512 =
	"8f0608aad7250ccfe62808169d464a1641535b41a73b4fbbc1eeec9c9e785bbd8f4860d571eb567ee1e7abbd89ac3d707a5f3e3a9e836ecaf38155793ce47d78"

-- As Arch Linux builds it (libxslt with its Python bindings, and
-- libxslt-docs), with Arch's patches (upstream fixes, CVE-2026-9947,
-- -11196, -125350, -153182, -153231 and -153258 among them) and upstream's
-- tests.
metadata({
	name = "libxslt",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "XML stylesheet transformation library",
	website = "https://gitlab.gnome.org/GNOME/libxslt/-/wikis/home",
	git = "https://gitlab.gnome.org/GNOME/libxslt",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libxslt authors",
		website = "https://gitlab.gnome.org/GNOME/libxslt",
	},
	bins = { "xslt-config", "xsltproc" },
	sub_bins = { docs = {} },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libexslt.so.0", "libxslt.so.1" },
			hints = { dnf = "libxslt", pacman = "libxslt" },
		},
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	provides = { "libxslt.so", "libexslt.so" },
	tags = { "c", "library", "cli", "xml", "xslt" },
	sources = {
		{
			url = "https://download.gnome.org/sources/libxslt/" .. (version:gsub("%.[^.]*$", "")) .. "/libxslt-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					-- the Python bindings build on libxml2's
					"zoi:@core/libxml2:python",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
				},
				optional = {
					"zoi:@core/python:for the Python bindings",
				},
			},
		},
	},
})

local src = "libxslt-" .. version

function prepare()
	-- Arch Linux's patches, in its order: a clearer test runner, then the
	-- security fixes.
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
	-- Arch Linux's options, with the Python bindings; built once for both
	-- sub-packages.
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--with-python=/usr/bin/python3",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	-- The documentation is its own sub-package, as in Arch Linux.
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "docs" then
		files.keep({ "usr/share/doc", "usr/share/gtk-doc" })
	else
		files.remove({ "usr/share/doc", "usr/share/gtk-doc" })
	end
	zlicense(src .. "/Copyright")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		sh.run([[test -d "$ROOT/usr/share/gtk-doc/html/libxslt"]])
		return true
	end
	-- Upstream's tests (the XSLT conformance and EXSLT suites), as Arch
	-- Linux runs them; then the staged xsltproc transforms a document, and
	-- the Python bindings load.
	autotools.check(src)
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		x="$ROOT/usr/bin/xsltproc"
		"$x" --version | grep -q 'libxslt'
		w="$(mktemp -d "$PWD/libxslt-test.XXXXXX")"
		cd "$w"
		printf '<list><item>b</item><item>a</item></list>\n' > in.xml
		cat > sort.xsl <<'XSL'
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
<xsl:output method="text"/>
<xsl:template match="/list">
<xsl:for-each select="item"><xsl:sort select="."/><xsl:value-of select="."/></xsl:for-each>
</xsl:template>
</xsl:stylesheet>
XSL
		test "$("$x" sort.xsl in.xml)" = ab
		cd - >/dev/null
		rm -rf "$w"
		sp="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
		PYTHONPATH="$sp" python3 -c 'import libxslt'
	]])
	return true
end
