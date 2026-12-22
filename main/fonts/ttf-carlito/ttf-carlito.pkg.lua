-- Upstream tags no releases: as Alpine Linux, the version is that of the
-- ChromeOS release the fonts first appeared in, and the commit is pinned.
local version = ZOI.VERSION or "20130920"
local commit = "64cab86c9b602088697294736b86f2831f3f44be"
local sh = REQUIRE("sh")
-- GitHub's archive of that commit; matches Alpine Linux's sha512sums.
-- Arch Linux builds a later commit from git (no published archive hash);
-- upstream publishes no signature.
local sha512 =
	"e09d2504041df26565417309880b93f907ce8a011b35376ac8a4591b85d2736a2a4a6df3fed53315f1c0e8639570c63c1c46871f459ef1d8b8ffdc6af5880c43"

-- Carlito, Google's sans-serif metric-compatible with Microsoft's Calibri
-- (the default font of Office documents since 2007), as Arch Linux
-- packages it: upstream's TrueType files (fonts are data, built upstream)
-- in /usr/share/fonts/carlito, and Arch's fontconfig file (files/:
-- Carlito as a sans-serif choice, sans-serif as its fallback). The
-- configuration is enabled with a link in /etc/fonts/conf.d, where
-- Zoidberg's fontconfig keeps its links (Arch Linux uses conf.default).
-- fontconfig's own 30-metric-aliases.conf maps Calibri to Carlito.

metadata({
	name = "ttf-carlito",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Google's Carlito font, metric-compatible with Calibri",
	website = "https://fonts.google.com/specimen/Carlito",
	git = "https://github.com/googlefonts/carlito",
	license = "OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Łukasz Dziedzic (tyPoland) and Google",
		website = "https://github.com/googlefonts/carlito",
	},
	-- As Arch Linux (Fedora's name).
	provides = { "google-crosextra-carlito-fonts" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/carlito/Carlito-Regular.ttf" },
		hints = { dnf = "google-carlito-fonts", pacman = "ttf-carlito", apt = "fonts-crosextra-carlito" },
	},
	tags = { "font", "truetype", "carlito", "metric-compatible" },
	sources = {
		{
			url = "https://github.com/googlefonts/carlito/archive/" .. commit .. ".tar.gz",
			name = "carlito-" .. commit .. ".tar.gz",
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

local src = "carlito-" .. commit

function package()
	sh.run(
		[[
		install -Dm644 "$SRC"/fonts/ttf/*.ttf -t "$ROOT/usr/share/fonts/carlito"
		avail="$ROOT/usr/share/fontconfig/conf.avail"
		install -Dm644 "$PKGLUADIR/files/62-carlito.conf" -t "$avail"
		install -d "$ROOT/etc/fonts/conf.d"
		ln -s ../../../usr/share/fontconfig/conf.avail/62-carlito.conf "$ROOT/etc/fonts/conf.d/62-carlito.conf"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/OFL.txt", "LICENSE")
end

function test()
	-- fontconfig reads the staged fonts, and the configuration is linked.
	sh.run([[
		d="$ROOT/usr/share/fonts/carlito"
		for style in Regular Bold Italic BoldItalic; do
			test -f "$d/Carlito-$style.ttf"
		done
		fc-query -f '%{family[0]}\n' "$d/Carlito-Regular.ttf" | grep -qxF Carlito
		test "$(readlink -f "$ROOT/etc/fonts/conf.d/62-carlito.conf")" = "$(readlink -f "$ROOT/usr/share/fontconfig/conf.avail/62-carlito.conf")"
	]])
	return true
end
