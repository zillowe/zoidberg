-- The date of Google's release (Caladea 1.002).
local version = ZOI.VERSION or "20130214"
local sh = REQUIRE("sh")
-- Google's ChromeOS distribution file, pinned by Fedora's sources file
-- (sha512). No signature is published.
local sha512 =
	"71f3cfcfbec33d8526184dce32f244f13b29f97aff31c0609487f27135adc0a4d5950e068f8be101e4fd06498cf103be68d781fc611142f060bbc9cb0b81273e"

-- Caladea, a serif metric-compatible with Microsoft's Cambria, with Arch
-- Linux's fontconfig file (files/: Caladea as a serif choice, serif as
-- its fallback), installed in /usr/share/fonts/caladea as Arch does.
-- Arch builds the 2020 OFL re-release from git (huertatipografica/
-- Caladea), for which no archive hash is published anywhere; this is
-- the 2013 release Fedora and Debian ship (Apache-2.0; the tarball has
-- no license text, so the Apache License 2.0 is in files/, as Fedora
-- adds it). The configuration is enabled with a link in /etc/fonts/
-- conf.d, where Zoidberg's fontconfig keeps its links. fontconfig's own
-- 30-metric-aliases.conf maps Cambria to Caladea.

metadata({
	name = "ttf-caladea",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Serif font family metric-compatible with Cambria",
	website = "https://fonts.google.com/specimen/Caladea",
	git = "https://github.com/huertatipografica/Caladea",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Carolina Giovagnoli and Andrés Torresi (Huerta Tipográfica) for Google",
		website = "https://github.com/huertatipografica/Caladea",
	},
	-- Fedora's name.
	provides = { "google-crosextra-caladea-fonts" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/caladea/Caladea-Regular.ttf" },
		hints = { dnf = "google-crosextra-caladea-fonts", pacman = "ttf-caladea", apt = "fonts-crosextra-caladea" },
	},
	tags = { "font", "truetype", "caladea", "metric-compatible" },
	sources = {
		{
			url = "https://commondatastorage.googleapis.com/chromeos-localmirror/distfiles/crosextrafonts-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	test = {
		required = {
			"zoi:@core/fontconfig",
		},
	},
})

local src = "crosextrafonts-" .. version

function package()
	sh.run(
		[[
		install -Dm644 "$SRC"/*.ttf -t "$ROOT/usr/share/fonts/caladea"
		avail="$ROOT/usr/share/fontconfig/conf.avail"
		install -Dm644 "$PKGLUADIR/files/62-caladea.conf" -t "$avail"
		install -d "$ROOT/etc/fonts/conf.d"
		ln -s ../../../usr/share/fontconfig/conf.avail/62-caladea.conf "$ROOT/etc/fonts/conf.d/62-caladea.conf"
	]],
		{ SRC = src }
	)
	zlicense("${pkgluadir}/files/LICENSE.Apache-2.0")
end

function test()
	-- fontconfig reads the staged fonts, and the configuration is linked.
	sh.run([[
		d="$ROOT/usr/share/fonts/caladea"
		for style in Regular Bold Italic BoldItalic; do
			test -f "$d/Caladea-$style.ttf"
		done
		fc-query -f '%{family[0]}\n' "$d/Caladea-Regular.ttf" | grep -qxF Caladea
		test "$(readlink -f "$ROOT/etc/fonts/conf.d/62-caladea.conf")" = "$(readlink -f "$ROOT/usr/share/fontconfig/conf.avail/62-caladea.conf")"
	]])
	return true
end
