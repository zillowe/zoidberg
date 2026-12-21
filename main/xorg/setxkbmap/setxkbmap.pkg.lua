local version = ZOI.VERSION or "1.3.5"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked
-- against its signature.
local sha512 =
	"57a7e4c0331f81e6e61240f0da69d536e0838c46191f789b7b2ca3a6a5a3d0169a28b71e108bbcf8d24d10068c63a7f65eb9196a3774dbd8a00db9ecc0df46a0"
-- Alan Coopersmith, who signed this release (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux's xorg-setxkbmap.

metadata({
	name = "setxkbmap",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Set the keyboard using the X Keyboard Extension",
	website = "https://gitlab.freedesktop.org/xorg/app/setxkbmap",
	git = "https://gitlab.freedesktop.org/xorg/app/setxkbmap",
	license = "HPND",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "setxkbmap" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "setxkbmap" },
		hints = { dnf = "setxkbmap", pacman = "xorg-setxkbmap" },
	},
	tags = { "x11", "xorg", "keyboard", "xkb" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/app/setxkbmap-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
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
					"zoi:@core/xorg/libxkbfile:dev",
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
			"zoi:@core/xorg/libxkbfile",
			"zoi:@core/xorg/libxrandr",
		},
	},
})

local src = "setxkbmap-" .. version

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
		"$ROOT/usr/bin/setxkbmap" -help 2>&1 | grep -q -- '-layout'
		ls "$ROOT"/usr/share/man/man1/setxkbmap.1* >/dev/null
	]],
		{ SRC = src, VER = version }
	)
	return true
end
