local version = ZOI.VERSION or "0.51.0"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest; its sha256 matches Arch Linux's
-- PKGBUILD.
local sha512 =
	"4c93cb26592ed0b1622d3b7800b5d6622ffa36f58ac73f2ef0bddfab522565fdfb8fa73d81914b9a202f1d62bc995a08960f8adb9f62c86918e75498e85fbfdf"

-- Upstream signs releases (Rodney Dawes, intltool's maintainer, key
-- 9EBD001680E8C8F9FAC61A9BE1A701D4C9DE75B5; listed as a valid key by Arch
-- Linux), but the key has no valid binding signature from the time of the
-- release, which Zoi's verifier (Sequoia's standard policy) rejects. The
-- pinned hash, checked as above, is the trust anchor.

-- As Arch Linux builds it, with its four patches in its order and
-- upstream's tests.
metadata({
	name = "intltool",
	repo = "core",
	version = version,
	revision = "2",
	description = "The internationalization tool collection",
	website = "https://launchpad.net/intltool",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The intltool authors",
		website = "https://launchpad.net/intltool",
	},
	bins = {
		"intltool-extract",
		"intltool-merge",
		"intltool-prepare",
		"intltool-update",
		"intltoolize",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "intltoolize" },
		hints = { dnf = "intltool", pacman = "intltool" },
	},
	tags = { "perl", "build-tool", "i18n" },
	sources = {
		{
			url = "https://launchpad.net/intltool/trunk/" .. version .. "/+download/intltool-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/perl/xml-parser",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/xml-parser",
		},
	},
})

local src = "intltool-" .. version

function prepare()
	-- Arch Linux's fixes, in its order: newer Perl, an atomic merge cache,
	-- distcheck, and a race in the merge cache (launchpad bug 1687644).
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# patches/0001-0004: Arch's, in Arch's order (same changes).
			for p in "$PKGLUADIR"/patches/000*.patch; do
				patch -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	zdoc(src .. "/doc/I18N-HOWTO")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then the staged
	-- intltool-merge puts a translation into a desktop file.
	autotools.check(src)
	sh.run([[
		export PATH="$ROOT/usr/bin:$PATH"
		test -f "$ROOT/usr/share/aclocal/intltool.m4"
		w="$(mktemp -d "$PWD/intltool-test.XXXXXX")"
		cd "$w"
		mkdir po
		printf 'msgid ""\nmsgstr "Content-Type: text/plain; charset=UTF-8\\n"\n\nmsgid "Zoi Tool"\nmsgstr "Zoi-Werkzeug"\n' > po/de.po
		printf '[Desktop Entry]\n_Name=Zoi Tool\nType=Application\n' > t.desktop.in
		intltool-merge -d -u po t.desktop.in t.desktop
		grep -qx 'Name=Zoi Tool' t.desktop
		grep -qx 'Name\[de\]=Zoi-Werkzeug' t.desktop
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
