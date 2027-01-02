local version = ZOI.VERSION or "2.31.8"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with its generated
-- configure script); the hash matches Alpine Linux's APKBUILD and
-- Fedora 43's sources file (sha512). Upstream signs nothing (Arch Linux
-- builds the git tag). Fedora's 2.31.7 has no upstream release or tag.
local sha512 =
	"a6a0aa1a90c95309cbbd76594725f31c2bad5a1bea389b274ae08d0ae20182ee75216d8af91e77fc09d88cd9134d2df88a5e5e2e92c6d361f6eb9886d0592601"

-- ibus-typing-booster, IBus's predictive input method: word completion
-- from the Hunspell dictionaries (through PyEnchant,
-- @main/python/pyenchant, and Enchant's Hunspell provider), the m17n
-- transliteration methods (@main/m17n-lib, @main/m17n-db), emoji and
-- Unicode symbol input, and the emoji-picker tool, as Arch Linux builds
-- it: Python with GTK 4 (or 3), its Unicode and CLDR data kept as
-- shipped and compressed with gzip, in /usr/lib/ibus. Fedora installs it
-- by default for many languages (its input-methods group).
-- Not packaged, and so left out (the engine works without them, with
-- slower or simpler matching): rapidfuzz (fast fuzzy emoji matching),
-- regex, pycountry and langtable (language names in the setup tool),
-- httpx (the Ollama assistant), NLTK and pykakasi. The Hunspell
-- dictionaries are packages of their own (@main/hunspell-en, ...).
-- Upstream's test suite needs a D-Bus session with dconf and Hunspell
-- dictionaries in seven languages (Arch Linux does not run it), and the
-- doctests Fedora runs expect langtable's language names; test()
-- byte-compiles every module (as Fedora's %check) and imports the
-- engine's core module.

metadata({
	name = "typing-booster",
	repo = "main/ibus",
	version = version,
	revision = "1",
	description = "Predictive input method for the IBus platform",
	website = "https://mike-fabian.github.io/ibus-typing-booster/",
	git = "https://github.com/mike-fabian/ibus-typing-booster",
	license = "GPL-3.0-or-later AND Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mike Fabian, Anish Patil and the ibus-typing-booster contributors",
		website = "https://github.com/mike-fabian/ibus-typing-booster",
	},
	bins = { "emoji-picker" },
	replaces = { "@main/ibus-typing-booster<=2.31.6" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "emoji-picker" },
		hints = { dnf = "ibus-typing-booster", pacman = "ibus-typing-booster", apt = "ibus-typing-booster" },
	},
	tags = { "python", "input-method", "i18n", "emoji" },
	sources = {
		{
			url = "https://github.com/mike-fabian/ibus-typing-booster/releases/download/"
				.. version
				.. "/ibus-typing-booster-"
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
					"zoi:@core/gettext",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/ibus:dev",
					-- The import check in test().
					"zoi:@core/python/pyxdg",
					"zoi:@main/enchant",
					"zoi:@main/ibus:libibus",
					"zoi:@main/m17n-db",
					"zoi:@main/m17n-lib",
					"zoi:@main/python/dbus-python",
					"zoi:@main/python/distro",
					"zoi:@main/python/pyenchant",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/python",
			"zoi:@core/python/pyxdg",
			"zoi:@main/dconf",
			"zoi:@main/enchant",
			"zoi:@main/enchant:hunspell",
			"zoi:@main/gdk-pixbuf2",
			"zoi:@main/gnome/gtk4",
			"zoi:@main/ibus",
			"zoi:@main/ibus:libibus",
			"zoi:@main/m17n-db",
			"zoi:@main/m17n-lib",
			"zoi:@main/pango",
			"zoi:@main/python/dbus-python",
			"zoi:@main/python/distro",
			"zoi:@main/python/pyenchant",
			"zoi:@main/python/pygobject",
		},
		optional = {
			"zoi:@main/hunspell-en: US English word completion",
			"zoi:@main/fonts/noto-fonts-emoji: color emoji in the candidates and emoji-picker",
			"zoi:@main/python/pyatspi: the active window in a GNOME Wayland session",
			"zoi:@main/python/pyaudio: a sound on errors",
			"zoi:@main/wl-clipboard: the primary selection on Wayland",
		},
	},
})

local src = "ibus-typing-booster-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			PYTHON=python3 ./configure --prefix=/usr \
				--sysconfdir=/etc \
				--localstatedir=/var \
				--libexecdir=/usr/lib/ibus
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	-- The Unicode and CLDR data compressed, as Arch Linux does (the
	-- engine reads the .gz files).
	sh.run([[
		cd "$ROOT/usr/share/ibus-typing-booster/data"
		gzip -nf --best ./*.txt ./*.json annotations/*.xml annotationsDerived/*.xml
	]])
	zlicense(src .. "/COPYING")
	-- In the git tag, but not in the release tarball.
	zlicense("${pkgluadir}/files/APACHE-LICENSE-2.0", "APACHE-LICENSE-2.0")
end

function test()
	-- Every module byte-compiles (as Fedora's %check) and the core module
	-- imports, then the staged engine, setup tool, emoji picker
	-- and the compressed data.
	sh.run([[
		for f in "$SRC"/engine/*.py "$SRC"/setup/*.py; do
			python3 -m py_compile "$f"
		done
		(cd "$SRC/engine" && LC_ALL=C.UTF-8 python3 -c 'import itb_util_core, hunspell_suggest')
		test -x "$ROOT/usr/lib/ibus/ibus-engine-typing-booster"
		test -x "$ROOT/usr/lib/ibus/ibus-setup-typing-booster"
		test -x "$ROOT/usr/bin/emoji-picker"
		grep -q '/usr/lib/ibus/ibus-engine-typing-booster' "$ROOT/usr/share/ibus/component/typing-booster.xml"
		d="$ROOT/usr/share/ibus-typing-booster/data"
		gzip -t "$d/UnicodeData.txt.gz" "$d/emoji-test.txt.gz" "$d/annotations/en.xml.gz"
		test -f "$ROOT/usr/share/glib-2.0/schemas/org.freedesktop.ibus.engine.typing-booster.gschema.xml"
	]], { SRC = src })
	return true
end
