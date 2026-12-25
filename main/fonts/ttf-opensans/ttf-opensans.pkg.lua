-- The font version (Open Sans 3.003) of the commit below.
local version = ZOI.VERSION or "3.003"
local sh = REQUIRE("sh")
-- Upstream tags no releases; this is GitHub's archive of the commit Arch
-- Linux packages for 3.003, and the hash matches Arch Linux's sha256sums.
-- Upstream publishes no signature.
local commit = "bd7e37632246368c60fdcbd374dbf9bad11969b6"
local sha256 = "a1b16d859522daa826fb093d791ee252a1627274ef1b90f2773d670eb73a2a92"

-- As Arch Linux packages it: the static TrueType fonts upstream builds and
-- keeps in the repository (fonts/ttf: the regular and condensed widths in
-- every weight), installed in /usr/share/fonts/TTF. Fedora ships Open Sans
-- as open-sans-fonts; no fontconfig file is needed (fontconfig's
-- 45-latin.conf and 60-latin.conf already know Open Sans as a sans-serif).

metadata({
	name = "ttf-opensans",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Sans-serif typeface commissioned by Google",
	website = "https://github.com/googlefonts/opensans",
	git = "https://github.com/googlefonts/opensans",
	license = "OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steve Matteson and the Open Sans Project authors",
		website = "https://github.com/googlefonts/opensans",
	},
	-- Fedora's name.
	provides = { "open-sans-fonts" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/TTF/OpenSans-Regular.ttf" },
		hints = { dnf = "open-sans-fonts", pacman = "ttf-opensans", apt = "fonts-open-sans" },
	},
	tags = { "font", "truetype", "sans-serif" },
	sources = {
		{
			url = "https://github.com/googlefonts/opensans/archive/" .. commit .. ".tar.gz",
			name = "ttf-opensans-" .. commit .. ".tar.gz",
			sha256 = sha256,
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

local src = "opensans-" .. commit

function package()
	sh.run(
		[[
		install -d "$ROOT/usr/share/fonts/TTF"
		install -m644 "$SRC"/fonts/ttf/*.ttf "$ROOT/usr/share/fonts/TTF/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/OFL.txt", "LICENSE")
end

function test()
	-- fontconfig reads the staged faces, the condensed ones included.
	sh.run([[
		d="$ROOT/usr/share/fonts/TTF"
		for s in Regular Bold Italic BoldItalic Light SemiBold ExtraBold; do
			fc-query -f '%{family[0]}\n' "$d/OpenSans-$s.ttf" | grep -qxF 'Open Sans'
		done
		test -f "$d/OpenSans-CondensedRegular.ttf"
	]])
	return true
end
