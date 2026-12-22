local version = ZOI.VERSION or "1.12.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches the sha256 FreeBSD's ports tree publishes (textproc/
-- xorg-sgml-doctools distinfo); it is not in Arch Linux's repositories.
local sha256 = "0a5d54c0706b4e89d5acd4d455db3745ab4ad26be627cce015b90ad403b56d6f"
-- Upstream signs the release with a subkey of
-- 4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E (Alan Coopersmith's earlier
-- key), a DSA-1024 key bound with SHA-1 self-signatures, which Zoi's
-- verifier (Sequoia's standard policy) rejects; the pinned hash is the
-- trust anchor.

-- The X.Org documentation style sheets and entities (xorg.css, the
-- DocBook XSL customisations and defs.ent) the X.Org libraries' protocol
-- specifications and manuals are built with, through xmlto; as Fedora's
-- xorg-x11-sgml-doctools, which libXdmcp's and the other specifications'
-- builds find with pkg-config.

metadata({
	name = "xorg-sgml-doctools",
	repo = "core/xorg",
	version = version,
	revision = "1",
	description = "X.Org SGML documentation generation tools",
	website = "https://gitlab.freedesktop.org/xorg/doc/xorg-sgml-doctools",
	git = "https://gitlab.freedesktop.org/xorg/doc/xorg-sgml-doctools",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "xorg-x11-sgml-doctools", apt = "xorg-sgml-doctools" },
	},
	tags = { "x11", "xorg", "documentation", "docbook" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/doc/xorg-sgml-doctools-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					-- for the check in test()
					"zoi:@core/pkgconf",
				},
			},
		},
	},
})

local src = "xorg-sgml-doctools-" .. version

function build()
	autotools.configure(src, {})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[[
		test -f "$ROOT/usr/share/sgml/X11/xorg.css"
		test -f "$ROOT/usr/share/sgml/X11/defs.ent"
		ls "$ROOT"/usr/share/sgml/X11/xorg-*.xsl >/dev/null
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion xorg-sgml-doctools)" = "$VER"
	]],
		{ VER = version }
	)
	return true
end
