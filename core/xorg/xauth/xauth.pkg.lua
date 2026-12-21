local version = ZOI.VERSION or "1.1.5"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"df94b59de49ced2490351b7ab42d56d3ef92077891b8ba7a73c53b6babb1facd250d934b82f36ee1ddc355dffefb8f52914d30893c9d578711264f82e9bf3cb9"
-- Alan Coopersmith, who signs X.Org releases (listed by Arch Linux).
local signing_keys = {
	"3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2",
}

-- As Arch Linux's xorg-xauth: the X authority file utility, which D-Bus's X11
-- autolaunch, ssh's X11 forwarding and display managers use to read and add
-- cookies.

metadata({
	name = "xauth",
	repo = "core/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X.Org authorization settings program",
	website = "https://gitlab.freedesktop.org/xorg/app/xauth",
	git = "https://gitlab.freedesktop.org/xorg/app/xauth",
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
	bins = { "xauth" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xauth" },
		hints = { dnf = "xorg-x11-xauth", pacman = "xorg-xauth" },
	},
	tags = { "c", "x11", "xorg", "auth" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/app/xauth-" .. version .. ".tar.xz",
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
					"zoi:@core/xorg/libxau:dev",
					"zoi:@core/xorg/libxext:dev",
					"zoi:@core/xorg/libxmu:dev",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xorgproto",
					"zoi:@core/xorg/xtrans",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxau",
			"zoi:@core/xorg/libxext",
			"zoi:@core/xorg/libxmu",
		},
	},
})

local src = "xauth-" .. version

function build()
	autotools.configure(src, {})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's check, then the staged xauth adds, lists and removes a
	-- cookie in a fresh authority file.
	sh.run(
		[[
		make -C "$SRC" check
		ls "$ROOT"/usr/share/man/man1/xauth.1* >/dev/null
		w="$(mktemp -d "$PWD/xauth-test.XXXXXX")"
		export XAUTHORITY="$w/auth"
		"$ROOT/usr/bin/xauth" add zoi/unix:7 MIT-MAGIC-COOKIE-1 0123456789abcdef0123456789abcdef
		"$ROOT/usr/bin/xauth" list | grep -q '^zoi/unix:7  MIT-MAGIC-COOKIE-1  0123456789abcdef0123456789abcdef$'
		"$ROOT/usr/bin/xauth" remove zoi/unix:7
		test -z "$("$ROOT/usr/bin/xauth" list)"
		rm -rf "$w"
	]],
		{ SRC = src }
	)
	return true
end
