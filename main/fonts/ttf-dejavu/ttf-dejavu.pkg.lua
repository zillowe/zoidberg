local version = ZOI.VERSION or "2.37"
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums. Upstream publishes no signature.
local sha512 =
	"bafa39321021097432777f0825d700190c23f917d754a4504722cd8946716c22c083836294dab7f3ae7cf20af63c4d0944f3423bf4aa25dbca562d1f30e00654"

-- The DejaVu fonts and fontconfig files, installed where Arch Linux installs
-- them (/usr/share/fonts/TTF, the configurations enabled). Arch Linux builds
-- the TrueType files from the git master branch with FontForge, which
-- Zoidberg does not have; this is upstream's last release, whose TrueType
-- files upstream built from the same sources (fonts are data). The
-- configurations are enabled with links in /etc/fonts/conf.d, where
-- Zoidberg's fontconfig keeps its links (Arch Linux uses conf.default).

metadata({
	name = "ttf-dejavu",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Font family based on the Bitstream Vera fonts with a wider range of characters",
	website = "https://dejavu-fonts.github.io/",
	git = "https://github.com/dejavu-fonts/dejavu-fonts",
	-- As Alpine Linux (Arch Linux has "custom"): the Bitstream Vera license;
	-- DejaVu's own changes are in the public domain.
	license = "Bitstream-Vera",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The DejaVu fonts team",
		website = "https://dejavu-fonts.github.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/TTF/DejaVuSans.ttf" },
		hints = { dnf = "dejavu-sans-fonts", pacman = "ttf-dejavu" },
	},
	tags = { "font", "truetype", "dejavu" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/project/dejavu/dejavu/" .. version .. "/dejavu-fonts-ttf-" .. version .. ".tar.bz2",
				"https://github.com/dejavu-fonts/dejavu-fonts/releases/download/version_"
					.. version:gsub("%.", "_")
					.. "/dejavu-fonts-ttf-"
					.. version
					.. ".tar.bz2",
			},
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

local src = "dejavu-fonts-ttf-" .. version

function package()
	sh.run(
		[[
		install -d "$ROOT/usr/share/fonts/TTF"
		install -m644 "$SRC"/ttf/*.ttf "$ROOT/usr/share/fonts/TTF/"
		avail="$ROOT/usr/share/fontconfig/conf.avail"
		install -d "$avail" "$ROOT/etc/fonts/conf.d"
		for f in "$SRC"/fontconfig/*.conf; do
			name="$(basename "$f")"
			install -m644 "$f" "$avail/$name"
			ln -s "../../../usr/share/fontconfig/conf.avail/$name" "$ROOT/etc/fonts/conf.d/$name"
		done
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- fontconfig reads the staged fonts, and every configuration is linked.
	sh.run([[
		d="$ROOT/usr/share/fonts/TTF"
		fc-query -f '%{family[0]}\n' "$d/DejaVuSans.ttf" | grep -qxF 'DejaVu Sans'
		fc-query -f '%{family[0]}\n' "$d/DejaVuSansMono.ttf" | grep -qxF 'DejaVu Sans Mono'
		fc-query -f '%{family[0]}\n' "$d/DejaVuSerif.ttf" | grep -qxF 'DejaVu Serif'
		n=0
		for f in "$ROOT"/usr/share/fontconfig/conf.avail/*.conf; do
			test -L "$ROOT/etc/fonts/conf.d/$(basename "$f")"
			n=$((n + 1))
		done
		test "$n" -gt 0
	]])
	return true
end
