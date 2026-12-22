local version = ZOI.VERSION or "2.9.3"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Release signing key (Thomas E. Dickey), as Arch Linux lists it.
local signing_key = "19882D92DDA4C400C22C0D56CC2AF4472167BE03"
-- Matches Fedora's sources file (sha512); Arch Linux publishes the sha256.
local sha512 =
	"96fe5d8b427c0ceeaaa1778d88dae21f4fde79781243428f0c47e2ffb6f32c4ca918d608a60c55975fb101d5aae710d3aa3a8d6af3316599307bf810c0c87144"

-- As Arch Linux: the text-mode web browser, with OpenSSL, IDN, IPv6,
-- gettext translations, colours and the external-program hooks. Its
-- `-dump` renders HTML as plain text, which docbook-utils' docbook2txt and
-- xdg-utils' usage texts are made with. The help pages go to
-- /usr/share/doc/lynx, which lynx.cfg points at.

metadata({
	name = "lynx",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A text browser for the World Wide Web",
	website = "https://lynx.invisible-island.net/",
	git = "https://github.com/ThomasDickey/lynx-snapshots",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas E. Dickey and the Lynx developers",
		website = "https://lynx.invisible-island.net/",
	},
	bins = { "lynx" },
	backup = { "${usrroot}/etc/lynx.cfg", "${usrroot}/etc/lynx.lss" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "lynx" },
		hints = { dnf = "lynx", pacman = "lynx", apt = "lynx" },
	},
	tags = { "c", "cli", "tui", "web", "browser" },
	sources = {
		{
			url = "https://invisible-mirror.net/archives/lynx/tarballs/lynx" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/brotli:dev",
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libidn2",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/brotli:libs",
			"zoi:@core/bzip2",
			"zoi:@core/glibc",
			"zoi:@core/libidn2",
			"zoi:@core/ncurses",
			"zoi:@core/openssl",
			"zoi:@core/zlib",
		},
	},
})

local src = "lynx" .. version

function build()
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--with-ssl=/usr",
		"--enable-externs",
		"--enable-default-colors",
		"--enable-nls",
		"--enable-ipv6",
		"--mandir=/usr/share/man",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- As Arch Linux: the help pages, where lynx.cfg points.
	sh.run(
		[[
		sed -i -e "s|^HELPFILE.*$|HELPFILE:file:///usr/share/doc/lynx/lynx_help/lynx_help_main.html|" \
			"$ROOT/etc/lynx.cfg"
		install -d "$ROOT/usr/share/doc/lynx"
		cp -rf "$SRC/lynx_help" "$ROOT/usr/share/doc/lynx"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- HTML rendered as text, as docbook2txt does, and the configuration.
	sh.run(
		[[
		t="$(mktemp -d)"
		printf '<html><body><h1>Zoi</h1><p>Hello <b>lynx</b>.</p></body></html>\n' > "$t/p.html"
		LYNX_CFG="$ROOT/etc/lynx.cfg" "$ROOT/usr/bin/lynx" -dump -nolist -force_html "$t/p.html" > "$t/out"
		grep -q 'Hello lynx.' "$t/out"
		"$ROOT/usr/bin/lynx" -version | grep -q "Lynx Version $VER"
		grep -q '^HELPFILE:file:///usr/share/doc/lynx/' "$ROOT/etc/lynx.cfg"
		test -f "$ROOT/usr/share/doc/lynx/lynx_help/lynx_help_main.html"
		rm -r "$t"
	]],
		{ VER = version }
	)
	return true
end
