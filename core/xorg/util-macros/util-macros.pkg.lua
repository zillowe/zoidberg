local version = ZOI.VERSION or "1.20.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums.
local sha512 =
	"7d5ae8dbb6c1977e40c024f63d1405e7d5a40a38b90b01208d8dc1f1548e309734d1dec177b68bbf342a4d7d56ab0cfb4c8c36575c6a774b5a76a88d926c6d7b"
-- Upstream signs the release with 4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E
-- (Alan Coopersmith's earlier key, listed by Arch Linux), but it is a DSA-1024
-- key bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's
-- standard policy) rejects; the pinned hash is the trust anchor.

-- As Arch Linux's xorg-util-macros: the autoconf macros (xorg-macros.m4) that
-- X.Org's modules use when their build system is regenerated, and its
-- pkg-config file.

metadata({
	name = "util-macros",
	repo = "core/xorg",
	version = version,
	revision = "1",
	description = "X.Org Autotools macros",
	website = "https://gitlab.freedesktop.org/xorg/util/macros",
	git = "https://gitlab.freedesktop.org/xorg/util/macros",
	license = "HPND-sell-variant AND MIT",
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
	tags = { "x11", "xorg", "autotools", "build" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/util/util-macros-" .. version .. ".tar.xz",
			sha512 = sha512,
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
	runtime = {
		required = {
			-- aclocal reads the macros.
			"zoi:@core/automake",
		},
	},
})

local src = "util-macros-" .. version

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
		test -f "$ROOT/usr/share/aclocal/xorg-macros.m4"
		grep -q "XORG_MACROS_VERSION" "$ROOT/usr/share/aclocal/xorg-macros.m4"
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion xorg-macros)" = "$VER"
	]],
		{ VER = version }
	)
	return true
end
