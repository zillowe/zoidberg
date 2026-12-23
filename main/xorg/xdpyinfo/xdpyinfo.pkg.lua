local version = ZOI.VERSION or "1.4.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked
-- against its signature.
local sha512 =
	"478dd3de58950eeca213a51820445e62a5a63b2fa9ff3505f22802a7980f855fc11f1465e57ff4c34cdf8df0a0ff3c576804ef44f11f3b52c1c9da4ecc5a62d3"
-- Alan Coopersmith, who signed this release (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux's xorg-xdpyinfo (the XKB, XF86VidMode, XInput,
-- RENDER, Composite, XINERAMA and XTEST reports; no DMX or XF86DGA, as
-- Arch).

metadata({
	name = "xdpyinfo",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Display information utility for X",
	website = "https://gitlab.freedesktop.org/xorg/app/xdpyinfo",
	git = "https://gitlab.freedesktop.org/xorg/app/xdpyinfo",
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
	bins = { "xdpyinfo" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xdpyinfo" },
		hints = { dnf = "xdpyinfo", pacman = "xorg-xdpyinfo" },
	},
	tags = { "x11", "xorg", "display", "debug" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/app/xdpyinfo-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxcb:dev",
					"zoi:@core/xorg/libxcomposite:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxinerama:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@core/xorg/libxxf86vm:dev",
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
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/libxcomposite",
			"zoi:@core/xorg/libxext",
			"zoi:@core/xorg/libxi",
			"zoi:@core/xorg/libxinerama",
			"zoi:@core/xorg/libxrender",
			"zoi:@core/xorg/libxtst",
			"zoi:@core/xorg/libxxf86vm",
		},
	},
})

local src = "xdpyinfo-" .. version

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
		"$ROOT/usr/bin/xdpyinfo" -version 2>&1 | grep -q "$VER"
		readelf -d "$ROOT/usr/bin/xdpyinfo" | grep -q 'libXi\.so'
	]],
		{ SRC = src, VER = version }
	)
	return true
end
