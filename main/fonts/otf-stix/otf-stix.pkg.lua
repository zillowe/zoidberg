local version = ZOI.VERSION or "2.13b171"
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (upstream attaches no files to its
-- releases); the hash matches Fedora's sources file (sha512,
-- stixfonts-2.13b171.tar.gz). Upstream publishes no signature.
local sha512 =
	"6d034ce6f760ba9ea571c715eff7c9d874e20f942b97613178dfb62f059d472d4648b2f5f91ec7c2da2b4d4347465c406f0ba630cf8180244af5d6dd1a2d9d3c"

-- STIX Two, the scientific and engineering typeface (text faces and the
-- OpenType math font), as Fedora's stix-fonts packages it: the static
-- OpenType fonts upstream builds and keeps in the release (fonts/
-- static_otf), installed in /usr/share/fonts/OTF. Fedora's fontconfig
-- grouping is a fontconfig-rpm-macros template, not a configuration file,
-- and is not carried over; STIX Two declares itself a serif and fontconfig
-- classifies it on its own.

metadata({
	name = "otf-stix",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "STIX Two, a scientific and engineering font family with OpenType math",
	website = "https://www.stixfonts.org/",
	git = "https://github.com/stipub/stixfonts",
	license = "OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The STI Pub Companies",
		website = "https://www.stixfonts.org/",
	},
	-- Fedora's name.
	provides = { "stix-fonts" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/OTF/STIXTwoText-Regular.otf" },
		hints = { dnf = "stix-fonts", apt = "fonts-stix" },
	},
	tags = { "font", "opentype", "serif", "math" },
	sources = {
		{
			url = "https://github.com/stipub/stixfonts/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "stixfonts-" .. version .. ".tar.gz",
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

local src = "stixfonts-" .. version

function package()
	sh.run(
		[[
		install -d "$ROOT/usr/share/fonts/OTF"
		install -m644 "$SRC"/fonts/static_otf/STIXTwoText-*.otf "$SRC"/fonts/static_otf/STIXTwoMath-*.otf "$ROOT/usr/share/fonts/OTF/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/OFL.txt", "LICENSE")
end

function test()
	-- fontconfig reads the text faces and the math font.
	sh.run([[
		d="$ROOT/usr/share/fonts/OTF"
		for s in Regular Italic Medium SemiBold Bold BoldItalic; do
			fc-query -f '%{family[0]}\n' "$d/STIXTwoText-$s.otf" | grep -qxF 'STIX Two Text'
		done
		fc-query -f '%{family[0]}\n' "$d/STIXTwoMath-Regular.otf" | grep -qxF 'STIX Two Math'
	]])
	return true
end
