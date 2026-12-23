local version = ZOI.VERSION or "1.37.1"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
local sha256 = "2dfab35ba4568b979590af2a7694714ed964bffff0ae0e22a1b64e8d73ddbae0"
-- GNOME publishes unsigned release tarballs (Arch Linux builds the git tag,
-- Alpine Linux GitLab's tag archive). The sha256 is the one GNOME publishes
-- next to the tarball (gtk-doc-<version>.sha256sum).
local series = version:match("^(%d+%.%d+)")

-- As Arch Linux builds it (meson, the autotools and CMake support files),
-- with upstream's test suite (which needs GLib and parameterized at
-- configure time), and the user manual (Mallard help in /usr/share/help,
-- with main/gnome/yelp-tools, as Arch Linux). dblatex (PDF output) is not
-- packaged, so gtkdoc-mkpdf has no backend. Arch's glib2-docs (GLib's API
-- reference, for cross links) is left out: glib2 does not build it.

metadata({
	name = "gtk-doc",
	repo = "core",
	version = version,
	revision = "2",
	description = "Documentation tool for public library API",
	website = "https://gitlab.gnome.org/GNOME/gtk-doc",
	git = "https://gitlab.gnome.org/GNOME/gtk-doc",
	license = "GPL-2.0-or-later AND GFDL-1.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Owen Taylor, Damon Chaplin, Stefan Sauer and the gtk-doc contributors",
		website = "https://gitlab.gnome.org/GNOME/gtk-doc",
	},
	bins = {
		"gtkdoc-check",
		"gtkdoc-depscan",
		"gtkdoc-fixxref",
		"gtkdoc-mkdb",
		"gtkdoc-mkhtml",
		"gtkdoc-mkhtml2",
		"gtkdoc-mkman",
		"gtkdoc-mkpdf",
		"gtkdoc-rebase",
		"gtkdoc-scan",
		"gtkdoc-scangobj",
		"gtkdocize",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gtkdoc-scan" },
		hints = { dnf = "gtk-doc", pacman = "gtk-doc", apt = "gtk-doc-tools" },
	},
	tags = { "documentation", "gnome", "c", "devel" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/gtk-doc/" .. series .. "/gtk-doc-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/gtk-doc/" .. series .. "/gtk-doc-" .. version .. ".tar.xz",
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
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/itstool",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/lxml",
					-- Checked for when the test suite is configured.
					"zoi:@core/python/parameterized",
					"zoi:@core/python/pygments",
					"zoi:@core/tar",
					"zoi:@core/xz",
					-- the user manual
					"zoi:@main/gnome/yelp-tools",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/docbook-xml",
			"zoi:@core/docbook-xsl",
			"zoi:@core/libxslt",
			"zoi:@core/pkgconf",
			"zoi:@core/python",
			"zoi:@core/python/lxml",
			"zoi:@core/python/pygments",
		},
	},
	test = {
		required = {
			"zoi:@core/bc",
		},
	},
})

local src = "gtk-doc-" .. version

function build()
	meson.setup(src, "build", { "-Dyelp_manual=true", "-Dtests=true" })
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING-DOCS")
end

function test()
	-- Upstream's test suite (unit tests and the documentation of its test
	-- libraries built end to end), as Arch Linux runs it; then the staged
	-- gtkdoc-scan finds the symbols of a header.
	meson.test("build")
	sh.run([[
		# The programs look for their Python package in /usr/share/gtk-doc.
		export PATH="$ROOT/usr/bin:$PATH"
		export PYTHONPATH="$ROOT/usr/share/gtk-doc/python"
		gtkdoc-scan --version | grep -qxF "$VER"
		test -f "$ROOT/usr/share/help/C/gtk-doc-manual/index.docbook"
		w="$(mktemp -d "$PWD/gtk-doc-test.XXXXXX")"
		cd "$w"
		mkdir src
		printf '/**\n * zoi_add:\n * @a: one\n * @b: two\n *\n * Returns: the sum\n */\nint zoi_add (int a, int b);\n' > src/zoi.h
		gtkdoc-scan --module=zoi --source-dir=src
		grep -q '<FUNCTION>' zoi-decl.txt
		grep -q 'zoi_add' zoi-decl-list.txt
		cd - >/dev/null
		rm -rf "$w"
	]], { VER = version })
	return true
end
