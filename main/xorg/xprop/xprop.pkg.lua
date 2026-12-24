local version = ZOI.VERSION or "1.2.8"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums.
local sha512 =
	"bdd9b02c4ee738bb4661c3acc901330e635b9967de5efb1615297f6b0ff3cdbd0eab6f63f80a605539090e8d62c611bb603da17477e16e3c0b26ff4314d0b664"
-- Upstream signs the release with 4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E
-- (Alan Coopersmith's earlier key, listed by Arch Linux), but it is a DSA-1024
-- key bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's
-- standard policy) rejects; the pinned hash is the trust anchor.

-- As Arch Linux's xorg-xprop.

metadata({
	name = "xprop",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Property displayer for X",
	website = "https://gitlab.freedesktop.org/xorg/app/xprop",
	git = "https://gitlab.freedesktop.org/xorg/app/xprop",
	license = "MIT-open-group",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "xprop" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xprop" },
		hints = { dnf = "xprop", pacman = "xorg-xprop" },
	},
	tags = { "x11", "xorg", "debug" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/app/xprop-" .. version .. ".tar.xz",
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
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/xorg/libx11",
		},
	},
})

local src = "xprop-" .. version

function build()
	autotools.configure(src, {})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream has no test suite; the staged program runs.
	sh.run(
		[[
		# It connects to a display before it reads its options.
		env -u DISPLAY "$ROOT/usr/bin/xprop" -version 2>&1 | grep -Eq "$VER|unable to open display"
		ls "$ROOT"/usr/share/man/man1/xprop.1* >/dev/null
	]],
		{ SRC = src, VER = version }
	)
	return true
end
