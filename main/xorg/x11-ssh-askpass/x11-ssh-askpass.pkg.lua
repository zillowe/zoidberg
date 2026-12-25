local version = ZOI.VERSION or "1.2.4.1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball, from Fedora's lookaside cache as Arch Linux fetches
-- it (upstream's server sends truncated files); the hash is the sha256 in
-- Arch Linux's PKGBUILD. Upstream signs nothing (and has made no release
-- since 2001).
local sha256 = "620de3c32ae72185a2c9aeaec03af24242b9621964e38eb625afb6cdb30b8c88"

-- x11-ssh-askpass, the small Xt passphrase dialog for ssh and ssh-add, as
-- Arch Linux builds it: configured for /usr/lib/ssh (where @core/openssh
-- looks for ssh-askpass), app-defaults in /usr/share/X11/app-defaults,
-- built with imake (@main/xorg/imake's xmkmf), with its manual page. The
-- licence is the README's copyright section, as Arch extracts it.

metadata({
	name = "x11-ssh-askpass",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lightweight passphrase dialog for SSH",
	website = "https://www.jmknoble.net/software/x11-ssh-askpass/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jim Knoble",
		website = "https://www.jmknoble.net/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/lib/ssh/x11-ssh-askpass" },
		hints = { pacman = "x11-ssh-askpass", apt = "ssh-askpass" },
	},
	tags = { "x11", "xorg", "ssh", "dialog" },
	sources = {
		{
			url = "https://pkgs.fedoraproject.org/repo/pkgs/openssh/x11-ssh-askpass-"
				.. version
				.. ".tar.gz/8f2e41f3f7eaa8543a2440454637f3c3/x11-ssh-askpass-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/xorg/libice",
					"zoi:@core/xorg/libsm",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@core/xorg/xorgproto",
					"zoi:@main/xorg/imake",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/xorg/libice",
			"zoi:@core/xorg/libsm",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxt",
		},
	},
})

local src = "x11-ssh-askpass-" .. version

function build()
	-- Arch Linux's build().
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure \
				--mandir=/usr/share/man \
				--libexecdir=/usr/lib/ssh \
				--with-app-defaults-dir=/usr/share/X11/app-defaults
			xmkmf
			make includes
			make
		]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install install.man
		# Arch Linux's licence file: the README's copyright section.
		sed '109,174p;d' "$SRC/README" > LICENSE-x11-ssh-askpass
	]],
		{ SRC = src }
	)
	zlicense("LICENSE-x11-ssh-askpass")
end

function test()
	-- The dialog needs a display: the staged program links Xt, with its
	-- resources and manual page.
	sh.run([[
		p="$ROOT/usr/lib/ssh/x11-ssh-askpass"
		test -x "$p"
		readelf -d "$p" | grep -qF '[libXt.so.6]'
		test -f "$ROOT/usr/share/X11/app-defaults/SshAskpass"
		ls "$ROOT"/usr/share/man/man1/x11-ssh-askpass.1* >/dev/null
		grep -qi 'copyright' LICENSE-x11-ssh-askpass
	]])
	return true
end
