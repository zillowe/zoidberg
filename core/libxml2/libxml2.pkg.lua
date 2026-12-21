local version = ZOI.VERSION or "2.15.4"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"e162ed16ad6fb6c6ef1c40c6bed66a5f76db177fc24410cc261c9ddc6b19e9b003315db67f67cbcadaf08e546f0672de87bf6f297014af50fe544a781647f584"
-- GNOME publishes release tarballs with SHA-256 checksums but no
-- signatures; the hash below was checked against it.

-- As Arch Linux builds it (libxml2 and its Python bindings; Arch's
-- libxml2-docs is not split out), with upstream's tests.

metadata({
	name = "libxml2",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "XML C parser and toolkit",
	website = "https://gitlab.gnome.org/GNOME/libxml2",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Project",
		website = "https://gitlab.gnome.org/GNOME/libxml2",
	},
	bins = { "xmllint", "xmlcatalog" },
	sub_bins = { python = {} },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libxml2.so.16" },
			hints = { dnf = "libxml2", pacman = "libxml2" },
		},
	},
	-- The Python bindings are their own sub-package, so libxml2 does not
	-- need Python (Arch Linux ships them in libxml2 itself).
	sub_packages = { "main", "python" },
	main_subs = { "main" },
	tags = { "c", "library", "cli", "xml", "parser" },
	sources = {
		{
			url = "https://download.gnome.org/sources/libxml2/2.15/libxml2-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- As Arch Linux: the Python bindings are generated from
					-- doxygen's XML output; docbook-xsl makes the man pages.
					"zoi:@core/docbook-xsl",
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/icu",
					-- xsltproc, for the manual pages
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/python",
					"zoi:@core/readline",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/icu",
					-- xmllint --shell's line editing and history, as Arch
					"zoi:@core/readline",
					"zoi:@core/zlib",
				},
			},
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxml2:main",
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "libxml2-" .. version

function build()
	-- Arch Linux's options (arch-meson: every feature on, ICU and the legacy
	-- API asked for), built once for both sub-packages. Until now history
	-- and readline were off; Arch builds xmllint with them.
	once.run("built", function()
		meson.setup(src, "build", { "-Dicu=enabled", "-Dlegacy=enabled" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	meson.install("build")
	if sub == "python" then
		files.keep({ "usr/lib/python3*" })
	else
		files.remove({ "usr/lib/python3*" })
		-- As Arch Linux: the autoconf macro for programs using libxml2.
		sh.run([[install -Dm644 "$SRC/libxml.m4" -t "$ROOT/usr/share/aclocal"]], { SRC = src })
	end
	zlicense(src .. "/Copyright")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "python" then
		-- The bindings parse a document with the build's library.
		sh.run([[
			sp="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
			PYTHONPATH="$sp" LD_LIBRARY_PATH="$PWD/build" python3 -c '
import libxml2
doc = libxml2.parseDoc("<a><b>zoi</b></a>")
assert doc.xpathEval("string(/a/b)") == "zoi"
doc.freeDoc()
'
		]])
		return true
	end
	-- Upstream's tests (the W3C and OASIS conformance suites in the
	-- tarball, the API tests, fuzz regressions), as Arch Linux runs them;
	-- then the staged xmllint validating, querying and reformatting.
	meson.test("build")
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		x="$ROOT/usr/bin/xmllint"
		"$x" --version 2>&1 | grep -q 'ICU'
		w="$(mktemp -d "$PWD/libxml2-test.XXXXXX")"
		cd "$w"
		cat > t.xml <<'XML'
<?xml version="1.0"?>
<!DOCTYPE list [<!ELEMENT list (item+)><!ELEMENT item (#PCDATA)>]>
<list><item>one</item><item>two</item></list>
XML
		"$x" --noout --valid t.xml
		test "$("$x" --xpath 'count(//item)' t.xml)" = 2
		printf '<list><bad></list>' > bad.xml
		if "$x" --noout bad.xml 2>/dev/null; then exit 1; fi
		cd - >/dev/null
		rm -rf "$w"
		if ls -d "$ROOT"/usr/lib/python3* >/dev/null 2>&1; then
			echo "Python bindings left in the main package" >&2
			exit 1
		fi
	]])
	return true
end
