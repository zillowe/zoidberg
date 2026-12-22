local version = ZOI.VERSION or "1.6.4"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums.
local sha512 =
	"6734860852715e5cb9d26259a173e42413fc037546ed7fa4173ffa802c2619ee0322bed228a28cd1911be759d860070867d9b89b115f37323cca1c9ef75354b9"
-- Upstream signs the release with 3C2C43D9447D5938EF4551EBE23B7E70B467F0BF
-- (Peter Hutterer, listed by Arch Linux), but that key is bound with SHA-1
-- self-signatures, which Zoi's verifier (Sequoia's standard policy)
-- rejects; the pinned hash is the trust anchor.

-- As Arch Linux's xorg-xinput.

metadata({
	name = "xinput",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Small command line tool to configure X input devices",
	website = "https://gitlab.freedesktop.org/xorg/app/xinput",
	git = "https://gitlab.freedesktop.org/xorg/app/xinput",
	-- Arch Linux has "custom"; COPYING holds HPND-sell-variant and MIT
	-- notices (as Fedora's xinput).
	license = "MIT AND HPND-sell-variant",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "xinput" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xinput" },
		hints = { dnf = "xinput", pacman = "xorg-xinput" },
	},
	tags = { "x11", "xorg", "input" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/app/xinput-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxfixes:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrandr:dev",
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
			"zoi:@core/xorg/libxi",
			"zoi:@core/xorg/libxinerama",
			"zoi:@core/xorg/libxrandr",
			-- as Arch Linux, which lists it as a dependency
			"zoi:@main/xorg/xrandr",
		},
	},
})

local src = "xinput-" .. version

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
		"$ROOT/usr/bin/xinput" --version 2>&1 | grep -q "$VER"
		ls "$ROOT"/usr/share/man/man1/xinput.1* >/dev/null
	]],
		{ SRC = src, VER = version }
	)
	return true
end
