local version = ZOI.VERSION or "0.6.13"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.6.13 tag; the hash matches Fedora's sources
-- file and Gentoo's Manifest (sha512). Upstream signs nothing.
local sha512 =
	"739e24821a363a087fb9df5651694f051286d4a15c3e51f2421a2aa60b1efe1da558b959ba22a0094e22854534ea5875498156e8ea2e198e31001aecab1a18df"

-- pinfo, a Lynx-style viewer for Info manuals and manual pages (ncurses),
-- as Fedora builds it (Arch Linux does not package it): bootstrapped with
-- autogen.sh, without readline, and with Fedora's patches (patches/): the
-- Info search path, xdg-open and xdg-email for links, the man page
-- handling, the nobody group that systemd defines, and build fixes for
-- current GCC (-fno-common, warnings, string overflow checks, C99
-- configure tests).

metadata({
	name = "pinfo",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lynx-style info and man page viewer",
	website = "https://github.com/baszoetekouw/pinfo",
	git = "https://github.com/baszoetekouw/pinfo",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Przemek Borys and Bas Zoetekouw",
		website = "https://github.com/baszoetekouw/pinfo",
	},
	bins = { "pinfo" },
	backup = { "${usrroot}/etc/pinforc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pinfo" },
		hints = { dnf = "pinfo", apt = "pinfo" },
	},
	tags = { "c", "cli", "documentation", "info", "man" },
	sources = {
		{
			url = "https://github.com/baszoetekouw/pinfo/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "pinfo-" .. version .. ".tar.gz",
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
					"zoi:@core/gettext",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/tar",
					"zoi:@core/texinfo",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
			-- links open in the desktop's browser and mail client
			"zoi:@main/xdg-utils",
		},
		optional = {
			"zoi:@core/man-db:for viewing manual pages",
		},
	},
})

local src = "pinfo-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in pinfo-0.6.9-infopath pinfo-0.6.9-xdg pinfo-0.6.10-man \
				pinfo-0.6.13-fnocommon pinfo-0.6.13-gccwarn pinfo-0.6.13-nogroup \
				pinfo-0.6.13-stringop-overflow pinfo-configure-c99; do
				patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$p.patch"
			done
			cd "$SRC"
			./autogen.sh
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, { "--sysconfdir=/etc", "--without-readline" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING")
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream has no tests: the staged pinfo's version, its
	-- configuration with Fedora's changes, its own Info manual, and its
	-- terminal library.
	sh.run(
		[[
		P="$ROOT/usr/bin/pinfo"
		"$P" --version | grep -F "$VER"
		grep -q '^HTTPVIEWER=xdg-open' "$ROOT/etc/pinforc"
		grep -q '^SAFE-GROUP=nobody' "$ROOT/etc/pinforc"
		ls "$ROOT"/usr/share/info/pinfo.info* >/dev/null
		ls "$ROOT"/usr/share/man/man1/pinfo.1* >/dev/null
		readelf -d "$P" | grep -q 'libncurses'
	]],
		{ VER = version }
	)
	return true
end
