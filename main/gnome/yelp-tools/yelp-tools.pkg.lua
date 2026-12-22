local version = ZOI.VERSION or "42.1"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag's commit, unsigned).
local sha512 = "e05a61d18179a9816ec38d1a2335091a3846cf74bb1ecec5374c9a13cc8962d14416208e04eec92f4ee43ec90e1992cc4a263bc4c267caac5d154a15f10d3006"
local major = version:match("^(%d+)")

-- Tools for building and checking Mallard and DocBook help, as Arch Linux
-- builds them: yelp-build (HTML, EPUB and cache output through yelp-xsl),
-- yelp-check (validation, links, status and style checks) and yelp-new
-- (page templates), the yelp.m4 autotools macros, the Meson helpers GNOME
-- modules use to translate help (itstool) and their own help pages
-- (-Dhelp=true). Upstream's tests run in test().

metadata({
	name = "yelp-tools",
	repo = "main/gnome",
	version = version,
	revision = "1",
	description = "Collection of tools for building and converting documentation",
	website = "https://gitlab.gnome.org/GNOME/yelp-tools",
	git = "https://gitlab.gnome.org/GNOME/yelp-tools",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shaun McCance and the Yelp contributors",
		website = "https://gitlab.gnome.org/GNOME/yelp-tools",
	},
	bins = { "yelp-build", "yelp-check", "yelp-new" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "yelp-build", "yelp-check", "yelp-new" },
		hints = { dnf = "yelp-tools", pacman = "yelp-tools", apt = "yelp-tools" },
	},
	tags = { "python", "documentation", "gnome", "mallard", "development" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/yelp-tools/" .. major .. "/yelp-tools-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/yelp-tools/" .. major .. "/yelp-tools-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/itstool",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/lxml",
					"zoi:@main/gnome/yelp-xsl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/docbook-xsl",
			"zoi:@core/itstool",
			"zoi:@core/libxml2",
			"zoi:@core/libxslt",
			"zoi:@core/python",
			"zoi:@core/python/lxml",
			"zoi:@main/gnome/yelp-xsl",
			"zoi:@main/python/mallard-ducktype",
		},
	},
})

local src = "yelp-tools-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dhelp=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them, then the staged tools
	-- building a Mallard page and checking its links. Validating it would
	-- need the schema from projectmallard.org.
	sh.run([=[
		meson test -C build --print-errorlogs
		w="$(mktemp -d "$PWD/yelp-tools-test.XXXXXX")"
		cat > "$w/index.page" <<'EOF'
<page xmlns="http://projectmallard.org/1.0/" type="guide" id="index">
  <title>Zoi Help</title>
  <p>A paragraph.</p>
</page>
EOF
		"$ROOT/usr/bin/yelp-check" links "$w/index.page"
		"$ROOT/usr/bin/yelp-build" html -o "$w/" "$w/index.page"
		grep -q 'Zoi Help' "$w/index.html"
		rm -rf "$w"
		test -f "$ROOT/usr/share/aclocal/yelp.m4"
	]=])
	return true
end
