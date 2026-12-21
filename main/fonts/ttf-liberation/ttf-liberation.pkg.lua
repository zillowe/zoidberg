local version = ZOI.VERSION or "2.1.5"
local sh = REQUIRE("sh")
-- Upstream's TrueType release (a GitHub release attachment), pinned by
-- Fedora's sources file and Alpine Linux's sha512sums. Upstream publishes
-- no signature.
local sha512 =
	"b9f178fae43c9214ba6de36c6da613fcf59bd98084058afaaa9151d00f2406942bc360430be0a8f35ea6b5529146eef371c7cf75bdd7910403d449254f943fed"
-- The attachment's ID in the release's download URL (it changes with
-- each release).
local attachment = "7261482"

-- The Liberation fonts (Sans, Serif, Mono), metric-compatible with Arial,
-- Times New Roman and Courier New: the documents LibreOffice opens keep
-- their layout. Installed where Arch Linux installs them
-- (/usr/share/fonts/liberation). Arch builds the TrueType files from the
-- SFD sources with FontForge, which Zoidberg does not have; this is
-- upstream's TrueType release of the same version, which upstream built
-- from those sources (fonts are data; Fedora and Alpine install it).
-- fontconfig's own configuration already maps Arial, Times New Roman and
-- Courier New to these families (30-metric-aliases.conf), so, as Arch,
-- no configuration is added.

metadata({
	name = "ttf-liberation",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Fonts metric-compatible with Arial, Times New Roman and Courier New",
	website = "https://github.com/liberationfonts/liberation-fonts",
	git = "https://github.com/liberationfonts/liberation-fonts",
	license = "OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Red Hat and the Liberation fonts contributors",
		website = "https://github.com/liberationfonts/liberation-fonts",
	},
	-- As Arch Linux: one of the fonts that satisfy "a TrueType font".
	provides = { "ttf-font" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/liberation/LiberationSans-Regular.ttf" },
		hints = { dnf = "liberation-fonts", pacman = "ttf-liberation", apt = "fonts-liberation2" },
	},
	tags = { "font", "truetype", "liberation", "metric-compatible" },
	sources = {
		{
			url = "https://github.com/liberationfonts/liberation-fonts/files/"
				.. attachment
				.. "/liberation-fonts-ttf-"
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

local src = "liberation-fonts-ttf-" .. version

function package()
	sh.run(
		[[
		install -Dm644 -t "$ROOT/usr/share/fonts/liberation" "$SRC"/*.ttf
		install -Dm644 -t "$ROOT/usr/share/doc/ttf-liberation" "$SRC/AUTHORS" "$SRC/README.md"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- fontconfig reads every staged family, in its four styles.
	sh.run([[
		d="$ROOT/usr/share/fonts/liberation"
		for fam in Sans Serif Mono; do
			for style in Regular Bold Italic BoldItalic; do
				test -f "$d/Liberation$fam-$style.ttf"
			done
			fc-query -f '%{family[0]}\n' "$d/Liberation$fam-Regular.ttf" | grep -qxF "Liberation $fam"
		done
	]])
	return true
end
