local version = ZOI.VERSION or "1.2.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- GitHub's archive of the 1.2.1 tag; the sha512 matches Fedora's sources,
-- Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 =
	"549874679a2d2979fca851ce762870165f5cbe60ba3f15e0690080506a78ea0b2c52833bbf7868eb3988fc377a103c31c62367fb9c5d1eb606e0660985f82ca4"

-- Reads and sets the clipboard and the selection of an X session, for
-- scripts and terminal programs. In a Wayland session it goes through
-- Xwayland; wl-clipboard is the native tool there. As Arch Linux.

metadata({
	name = "xsel",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Reads and sets the X selection and clipboard",
	website = "https://vergenet.net/~conrad/software/xsel/",
	git = "https://github.com/kfish/xsel",
	license = "HPND-sell-variant",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Conrad Parker",
		website = "https://vergenet.net/~conrad/",
	},
	bins = { "xsel" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "xsel" },
		hints = { dnf = "xsel", pacman = "xsel", apt = "xsel" },
	},
	tags = { "c", "x11", "clipboard", "cli" },
	sources = {
		{
			url = "https://github.com/kfish/xsel/archive/" .. version .. ".tar.gz",
			name = "xsel-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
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

local src = "xsel-" .. version

function prepare()
	-- The archive has no configure script.
	sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
end

function build()
	autotools.configure(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- As Alpine Linux: the rest needs an X server.
	sh.run([[
		"$ROOT/usr/bin/xsel" --version | grep -qF "$VER"
		"$ROOT/usr/bin/xsel" --help > /dev/null
	]], { VER = version })
	return true
end
