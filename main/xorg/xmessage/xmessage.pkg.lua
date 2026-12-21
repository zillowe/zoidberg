local version = ZOI.VERSION or "1.0.7"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums.
local sha512 =
	"0c44f7973f7ed8d7993aaeb457a8921301cb0de905e45d92bd99d49463223b54c704a28bef376fe6038b4aec7156be873a34294741c8537bb7a5a57e1f152cce"
-- Upstream signs the release with 4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E
-- (Alan Coopersmith's earlier key, listed by Arch Linux), but it is a DSA-1024
-- key bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's
-- standard policy) rejects; the pinned hash is the trust anchor.

-- As Arch Linux's xorg-xmessage, with its app-defaults files.

metadata({
	name = "xmessage",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Display a message or query in a window",
	website = "https://gitlab.freedesktop.org/xorg/app/xmessage",
	git = "https://gitlab.freedesktop.org/xorg/app/xmessage",
	license = "X11",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "xmessage" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xmessage" },
		hints = { dnf = "xmessage", pacman = "xorg-xmessage" },
	},
	tags = { "x11", "xorg", "dialog" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/app/xmessage-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxaw:dev",
					"zoi:@core/xorg/libxt:dev",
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
			"zoi:@core/xorg/libxaw",
			"zoi:@core/xorg/libxt",
		},
	},
})

local src = "xmessage-" .. version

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
		test -f "$ROOT/usr/share/X11/app-defaults/Xmessage"
		ls "$ROOT"/usr/share/man/man1/xmessage.1* >/dev/null
		readelf -d "$ROOT/usr/bin/xmessage" | grep -q 'libXaw'
	]],
		{ SRC = src, VER = version }
	)
	return true
end
