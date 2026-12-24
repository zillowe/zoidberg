local version = ZOI.VERSION or "1.5.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked
-- against its signature.
local sha512 =
	"2758615a3d212cc53540cd76199d7a03580702a7b776c430984db33c5368a19620cf54b7ac8e193a4c4036bc40373a933c01473d2f2ce982ce2c6b48379da5e5"
-- Alan Coopersmith, who signed this release (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux's xorg-xrandr, which leaves out the xkeystone script
-- (it needs nickle, which Zoidberg does not have).

metadata({
	name = "xrandr",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Primitive command line interface to the RandR extension",
	website = "https://gitlab.freedesktop.org/xorg/app/xrandr",
	git = "https://gitlab.freedesktop.org/xorg/app/xrandr",
	license = "HPND-sell-variant",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "xrandr" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xrandr" },
		hints = { dnf = "xrandr", pacman = "xorg-xrandr" },
	},
	tags = { "x11", "xorg", "display", "randr" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/app/xrandr-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxrandr:dev",
					"zoi:@core/xorg/libxrender:dev",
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
			"zoi:@core/xorg/libxrandr",
		},
	},
})

local src = "xrandr-" .. version

function build()
	autotools.configure(src, {})
	autotools.make(src)
end

function package()
	autotools.install(src)
	files.remove({ "usr/bin/xkeystone" })
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream has no test suite; the staged program runs.
	sh.run(
		[[
		"$ROOT/usr/bin/xrandr" --version 2>&1 | grep -q "$VER"
		test ! -e "$ROOT/usr/bin/xkeystone"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
