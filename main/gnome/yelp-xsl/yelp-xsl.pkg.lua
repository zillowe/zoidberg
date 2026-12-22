local version = ZOI.VERSION or "49.0"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 = "0a79fa988673276f14cc9fbe9a18fbf63cd8d4864451af447d7353e8d03630525bf5905fc42bf68f7b6f4326f3fed69874b4c0d587289a4e173faf191ac071ff"
local major = version:match("^(%d+)")

-- Yelp's document transformations, as Arch Linux builds them: the XSLT
-- stylesheets turning Mallard, DocBook and DITA (-Ddita=true) help into
-- HTML, with their JavaScript, icons, translated strings (itstool) and
-- pkg-config file. Yelp renders help with them and yelp-tools builds help
-- with them. Upstream's tests run in test() as Arch Linux runs them.

metadata({
	name = "yelp-xsl",
	repo = "main/gnome",
	version = version,
	revision = "1",
	description = "Document transformations from Yelp",
	website = "https://gitlab.gnome.org/GNOME/yelp-xsl",
	git = "https://gitlab.gnome.org/GNOME/yelp-xsl",
	license = "BSD-3-Clause AND GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shaun McCance and the Yelp contributors",
		website = "https://gitlab.gnome.org/GNOME/yelp-xsl",
	},
	bins = {},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "yelp-xsl", pacman = "yelp-xsl", apt = "yelp-xsl" },
	},
	tags = { "xslt", "documentation", "gnome", "mallard", "docbook" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/yelp-xsl/" .. major .. "/yelp-xsl-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/yelp-xsl/" .. major .. "/yelp-xsl-" .. version .. ".tar.xz",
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
					"zoi:@core/gettext",
					"zoi:@core/itstool",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
				},
			},
		},
	},
})

local src = "yelp-xsl-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddita=true" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.GPL")
	zlicense(src .. "/COPYING.LGPL")
	zlicense(src .. "/COPYING.MIT")
end

function test()
	-- Upstream's tests, as Arch Linux runs them, then the staged
	-- stylesheets: a Mallard page through the HTML transformation.
	sh.run([=[
		meson test -C build --print-errorlogs
		x="$ROOT/usr/share/yelp-xsl/xslt"
		test -f "$x/mallard/html/mal2html.xsl"
		test -f "$x/docbook/html/db2html.xsl"
		test -f "$x/dita/html/dita2html.xsl"
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion yelp-xsl)" = "$VER"
		w="$(mktemp -d "$PWD/yelp-xsl-test.XXXXXX")"
		cat > "$w/index.page" <<'EOF'
<page xmlns="http://projectmallard.org/1.0/" type="guide" id="index">
  <title>Zoi Help</title>
  <p>A paragraph.</p>
</page>
EOF
		(cd "$w" && xsltproc "$x/mallard/html/mal2html.xsl" index.page >/dev/null)
		grep -q 'Zoi Help' "$w/index.html"
		rm -rf "$w"
	]=], { VER = version })
	return true
end
