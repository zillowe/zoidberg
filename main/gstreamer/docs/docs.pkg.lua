local version = ZOI.VERSION or "1.28.10"
local sh = REQUIRE("sh")
-- Upstream's documentation release tarball; the hash matches Fedora's
-- sources file (gstreamer1-doc), and the release is also checked against
-- its signature, as Arch Linux checks it.
local sha512 =
	"d3e3d1500bd5f8461c0de47f06e9eae7c3f36f0c8970d031ec50a3b5ba92ab1f50685d40fb50141b89258c0b753d27b045a756ff6ae8d672742eb43790c24ef4"
-- Tim-Philipp Müller, who signs GStreamer releases (listed by Arch Linux).
local signing_keys = {
	"D637032E45B8C6585B9456565D2EEE6F6F349D7C",
}

-- As Arch Linux's gstreamer-docs (and Fedora's gstreamer1-doc): the
-- GStreamer documentation (the API reference of every module and plugin,
-- the tutorials, the application and plugin writer's guides) as upstream
-- releases it, HTML and a Devhelp book generated with hotdoc. GStreamer's
-- modules do not build it on their own: since 1.28 each module's -Ddoc
-- only writes hotdoc configuration for the monorepo's gst-docs project,
-- which assembles the site from every module's build tree; the release
-- tarball is that site. It is documentation (HTML, CSS, JavaScript and
-- images), not compiled code, and needs no build.

metadata({
	name = "docs",
	repo = "main/gstreamer",
	version = version,
	revision = "1",
	description = "GStreamer documentation: API reference, tutorials and guides",
	website = "https://gstreamer.freedesktop.org/documentation/",
	git = "https://gitlab.freedesktop.org/gstreamer/gstreamer",
	license = "(BSD-2-Clause OR MIT OR LGPL-2.1-or-later) AND CC-BY-SA-4.0 AND LGPL-2.1-or-later AND MIT AND OPUBL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GStreamer developers",
		website = "https://gstreamer.freedesktop.org/",
	},
	replaces = { "@main/gstreamer-docs<=1.28.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gstreamer1-doc", pacman = "gstreamer-docs", apt = "gstreamer1.0-doc" },
	},
	tags = { "documentation", "gstreamer", "multimedia" },
	sources = {
		{
			url = "https://gstreamer.freedesktop.org/src/gstreamer-docs/gstreamer-docs-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

local src = "gstreamer-docs-" .. version

function package()
	-- As Arch Linux's package_gstreamer-docs(): the Devhelp book in
	-- /usr/share/devhelp, the HTML site and README in the documentation
	-- directory.
	sh.run(
		[[
		cd "$SRC"
		mkdir -p "$ROOT/usr/share" "$ROOT/usr/share/doc/gstreamer"
		cp -a devhelp "$ROOT/usr/share/"
		cp -a html README* "$ROOT/usr/share/doc/gstreamer/"
		install -Dm644 -t "$ROOT/usr/share/licenses/gstreamer-docs" COPYING LICENSE*
	]],
		{ SRC = src }
	)
end

function test()
	-- No test suite: the staged site and Devhelp book.
	sh.run([[
		d="$ROOT/usr/share/doc/gstreamer/html"
		test -s "$d/index.html"
		find "$d" -name 'gstelement.html' -print -quit | grep -q .
		find "$ROOT/usr/share/devhelp/books" -name '*.devhelp2' -print -quit | grep -q .
		test -s "$ROOT/usr/share/licenses/gstreamer-docs/LICENSE.CC-BY-SA-4.0"
	]])
	return true
end
