local version = ZOI.VERSION or "2026.1"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha256 = "c316d6c04699976b6823912aae1fb2a6a3ffa2553b422be88fb56eb881acf479"
-- GNOME publishes unsigned release tarballs (Arch Linux builds the git tag
-- signed by Emmanuele Bassi, which needs a checkout; Alpine Linux GitLab's
-- tag archive). The sha256 is the one GNOME publishes next to the tarball
-- (gi-docgen-<version>.sha256sum).
local series = version:match("^(%d+)")

-- As Arch Linux builds it: a wheel built with setuptools and installed
-- with installer, and upstream's unit tests. Graphviz draws the class
-- hierarchy graphs; Arch Linux requires it, here it is optional
-- (main/graphviz): pango, gdk-pixbuf2, librsvg and glib2 build their
-- references with gi-docgen and graphviz needs them, so a required
-- dependency would be a build cycle. Without dot the pages are made without
-- the graphs; the tests run with it.
-- Arch also lists python-magic, which gi-docgen does not import; it is
-- left out.

-- First build: while true, the tests go without @main/graphviz (graphviz
-- needs this package through the references above, a cycle among packages
-- never published before): the dot rendering tests are skipped. The
-- dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "gi-docgen",
	repo = "core",
	version = version,
	revision = "3",
	description = "Documentation generator for GObject-based libraries",
	website = "https://gnome.pages.gitlab.gnome.org/gi-docgen/",
	git = "https://gitlab.gnome.org/GNOME/gi-docgen",
	license = "Apache-2.0 OR GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Emmanuele Bassi and the gi-docgen contributors",
		website = "https://gitlab.gnome.org/GNOME/gi-docgen",
	},
	bins = { "gi-docgen" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gi-docgen" },
		hints = { dnf = "gi-docgen", pacman = "gi-docgen", apt = "gi-docgen" },
	},
	tags = { "python", "documentation", "gnome", "devel" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gi-docgen/" .. series .. "/gi-docgen-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gi-docgen/" .. series .. "/gi-docgen-" .. version .. ".tar.xz",
			},
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/python",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/markdown",
			"zoi:@core/python/markupsafe",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pygments",
			"zoi:@core/python/typogrify",
		},
		optional = {
			"zoi:@main/graphviz:class hierarchy graphs",
		},
	},
	test = {
		required = {
			"zoi:@core/python/jinja2",
			"zoi:@core/python/markdown",
			"zoi:@core/python/markupsafe",
			"zoi:@core/python/packaging",
			"zoi:@core/python/pygments",
			"zoi:@core/python/typogrify",
			full_build_only("zoi:@main/graphviz"),
		},
	},
})

local src = "gi-docgen-" .. version

function build()
	python.build(src)
end

function package()
	python.install(src)
	-- The program is offered under either license; the templates' fonts
	-- and scripts and the test data come under the others in LICENSES/.
	for _, l in ipairs({
		"Apache-2.0",
		"BSD-2-Clause",
		"CC-BY-SA-3.0",
		"CC0-1.0",
		"GPL-2.0-or-later",
		"GPL-3.0-or-later",
		"LGPL-2.0-or-later",
		"MIT",
		"MPL-1.1",
		"OFL-1.1",
	}) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test()
	-- Upstream's unit tests (unittest, from the source tree); then the
	-- staged program makes the reference of a small GIR namespace (one that
	-- includes no other, so GLib's GIR files are not needed).
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		cd "$SRC"
		if [ "$FIRST_BUILD" = 0 ]; then
			python3 -m unittest discover -v tests
		else
			# Without dot (the first build): all but the dot renderer's.
			python3 - <<'PY'
import sys
import unittest


def without_dot(suite):
    kept = unittest.TestSuite()
    for t in suite:
        if isinstance(t, unittest.TestSuite):
            kept.addTest(without_dot(t))
        elif type(t).__name__ != "TestDotRenderer":
            kept.addTest(t)
    return kept


tests = without_dot(unittest.defaultTestLoader.discover("tests"))
sys.exit(not unittest.TextTestRunner(verbosity=2).run(tests).wasSuccessful())
PY
		fi
		cd - >/dev/null
		w="$(mktemp -d "$PWD/gi-docgen-test.XXXXXX")"
		cd "$w"
		cat > Zoi-1.0.gir <<'XML'
<?xml version="1.0"?>
<repository version="1.2" xmlns="http://www.gtk.org/introspection/core/1.0"
            xmlns:c="http://www.gtk.org/introspection/c/1.0">
  <namespace name="Zoi" version="1.0" shared-library="libzoi.so"
             c:identifier-prefixes="Zoi" c:symbol-prefixes="zoi">
    <function name="add" c:identifier="zoi_add">
      <doc xml:space="preserve" filename="zoi.c" line="1">Adds two numbers.</doc>
      <return-value transfer-ownership="none"><type name="gint" c:type="int"/></return-value>
      <parameters>
        <parameter name="a" transfer-ownership="none"><type name="gint" c:type="int"/></parameter>
        <parameter name="b" transfer-ownership="none"><type name="gint" c:type="int"/></parameter>
      </parameters>
    </function>
  </namespace>
</repository>
XML
		cat > zoi.toml <<'TOML'
[library]
version = "1.0"
description = "Zoi test library"
authors = "Zillowe Foundation"
license = "MIT"
TOML
		PYTHONPATH="$site" "$ROOT/usr/bin/gi-docgen" generate --config zoi.toml \
			--output-dir out --no-namespace-dir Zoi-1.0.gir
		test -f out/index.html
		# (Typogrify keeps the last two words together.)
		grep -qF 'Adds two&nbsp;numbers.' out/func.add.html
		# The hierarchy graphs: dot renders gi-docgen's SVG.
		if [ "$FIRST_BUILD" = 0 ]; then
			PYTHONPATH="$site" python3 -c '
from gidocgen import utils
assert "<svg" in utils.render_dot("graph { a -- b }", output_format="svg")
'
		fi
		cd - >/dev/null
		rm -rf "$w"
	]=],
		{ SRC = src, FIRST_BUILD = first_build and "1" or "0" }
	)
	return true
end
