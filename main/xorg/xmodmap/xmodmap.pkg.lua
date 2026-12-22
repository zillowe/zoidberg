local version = ZOI.VERSION or "1.0.12"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked
-- against its signature.
local sha512 =
	"2319f1b7eee54d650930c9e16c06e8db5a0c19eaef1902d6196d666bcab8bc288baaea65d3b561e117fc98b918cbcd9c2660c91c556f3fa08e0f57a8f0d38f82"
-- Alan Coopersmith, who signed this release (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux's xorg-xmodmap.

metadata({
	name = "xmodmap",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utility for modifying keymaps and button mappings",
	website = "https://gitlab.freedesktop.org/xorg/app/xmodmap",
	git = "https://gitlab.freedesktop.org/xorg/app/xmodmap",
	license = "MIT AND MIT-open-group",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "xmodmap" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xmodmap" },
		hints = { dnf = "xmodmap", pacman = "xorg-xmodmap" },
	},
	tags = { "x11", "xorg", "keyboard" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/app/xmodmap-" .. version .. ".tar.xz",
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

local src = "xmodmap-" .. version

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
		"$ROOT/usr/bin/xmodmap" -version 2>&1 | grep -q "$VER"
		ls "$ROOT"/usr/share/man/man1/xmodmap.1* >/dev/null
	]],
		{ SRC = src, VER = version }
	)
	return true
end
