local version = ZOI.VERSION or "1.2.3"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked
-- against its signature.
local sha512 =
	"4dbbfd38afc9c795de3671a37e377247dc598b9c1352f6f07158fb716437f0465fb5db4eee22d74ebee93dff4a3ef1c1e4268f333cea0d8f02d1fa10104ac748"
-- Alan Coopersmith, who signed this release (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux's xorg-xrdb: resource files are preprocessed with
-- GCC's cpp (or mcpp), found at run time.

metadata({
	name = "xrdb",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X server resource database utility",
	website = "https://gitlab.freedesktop.org/xorg/app/xrdb",
	git = "https://gitlab.freedesktop.org/xorg/app/xrdb",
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
	bins = { "xrdb" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xrdb" },
		hints = { dnf = "xrdb", pacman = "xorg-xrdb" },
	},
	tags = { "x11", "xorg", "resources" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/app/xrdb-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxmu:dev",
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
			"zoi:@core/xorg/libxmu",
		},
		optional = {
			"zoi:@core/gcc:to preprocess resource files (cpp)",
		},
	},
})

local src = "xrdb-" .. version

function build()
	autotools.configure(src, { "--with-cpp=/usr/bin/cpp,/usr/bin/mcpp" })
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
		"$ROOT/usr/bin/xrdb" -version 2>&1 | grep -q "$VER"
		ls "$ROOT"/usr/share/man/man1/xrdb.1* >/dev/null
	]],
		{ SRC = src, VER = version }
	)
	return true
end
