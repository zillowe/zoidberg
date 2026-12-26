local version = ZOI.VERSION or "1.4.42"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with its generated
-- configure script); the hash matches Fedora's sources file (sha512; the
-- file Fedora keeps has the release asset's size). Upstream signs nothing.
local sha512 =
	"4ee54f279511bc917c894954afff8d2da65fa3cc61425bdb57f15d6dd70bbf5df6a1f30812c49ec584cfb88924109d6500cc21733f49f442baf212578bcd777d"

-- IBus's m17n engine: the input methods of m17n-db (@main/m17n-db) for
-- Indic, South-East Asian, African and many other scripts, through
-- m17n-lib (@main/m17n-lib), as Fedora builds it (Arch Linux's package is
-- years behind): the engine and its GTK 4 setup tool, in /usr/lib/ibus.
-- Upstream's tests run in test(), as Fedora's %check runs them. Fedora
-- Workstation installs it by default (its input-methods group).

metadata({
	name = "m17n",
	repo = "main/ibus",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "M17N engine for IBus",
	website = "https://github.com/ibus/ibus-m17n",
	git = "https://github.com/ibus/ibus-m17n",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daiki Ueno, Peng Huang, Mike Fabian and the ibus-m17n contributors",
		website = "https://github.com/ibus/ibus-m17n",
	},
	replaces = { "@main/ibus-m17n<=1.4.42" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "ibus-m17n", pacman = "ibus-m17n", apt = "ibus-m17n" },
	},
	tags = { "c", "input-method", "i18n" },
	sources = {
		{
			url = "https://github.com/ibus/ibus-m17n/releases/download/"
				.. version
				.. "/ibus-m17n-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/gnome/gtk4:dev",
					"zoi:@main/ibus:dev",
					"zoi:@main/m17n-db",
					"zoi:@main/m17n-lib:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/ibus",
			"zoi:@main/ibus:libibus",
			"zoi:@main/m17n-db",
			"zoi:@main/m17n-lib",
		},
	},
})

local src = "ibus-m17n-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--libexecdir=/usr/lib/ibus",
			"--disable-static",
			"--with-gtk=4.0",
		})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Fedora's %check), then the staged engine, setup
	-- tool and component.
	sh.run([[
		make -C "$SRC" check
		readelf -d "$ROOT/usr/lib/ibus/ibus-engine-m17n" | grep -q 'libm17n'
		readelf -d "$ROOT/usr/lib/ibus/ibus-setup-m17n" | grep -q 'libgtk-4\.so'
		grep -q '/usr/lib/ibus/ibus-engine-m17n' "$ROOT/usr/share/ibus/component/m17n.xml"
		test -s "$ROOT/usr/share/ibus-m17n/default.xml"
		test -f "$ROOT/usr/share/glib-2.0/schemas/org.freedesktop.ibus.engine.m17n.gschema.xml"
	]], { SRC = src })
	return true
end
