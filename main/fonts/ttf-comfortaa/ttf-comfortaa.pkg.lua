-- The font version (Comfortaa 3.105) of the commit below.
local version = ZOI.VERSION or "3.105"
local sh = REQUIRE("sh")
-- Upstream's last tag is 3.101; Fedora packages the later commit below,
-- which carries 3.105. GitHub's archive of it; the hash matches Fedora's
-- sources file (sha512, comfortaa-2a87ac6.tar.gz). Upstream publishes no
-- signature.
local commit = "2a87ac6f6ea3495150bfa00d0c0fb53dd0a2f11b"
local sha512 =
	"ce442c080d89d527de8a018045e3c54b348a87c4b0015a20423b92797b124a2288f12bab0f3413e10d36857ea7a9ba6b68dc65678db1717d969a7d3e9535d559"

-- Comfortaa, a rounded geometric sans-serif, as Fedora's
-- aajohan-comfortaa-fonts packages it: the static OpenType fonts upstream
-- builds and keeps in the repository (fonts/OTF and fonts/otf: Light,
-- Regular, Medium, SemiBold, Bold), installed in /usr/share/fonts/OTF.
-- Fedora's fontconfig file (files/61-aajohan-comfortaa-fonts.conf: sans-serif
-- as Comfortaa's fallback, and Comfortaa as a sans-serif choice) is
-- installed in conf.avail but not enabled: enabled, it would put Comfortaa
-- ahead of Noto Sans (66-noto-sans.conf) as the default sans-serif.

metadata({
	name = "ttf-comfortaa",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Rounded geometric sans-serif typeface",
	website = "https://github.com/googlefonts/comfortaa",
	git = "https://github.com/googlefonts/comfortaa",
	license = "OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Johan Aakerlund",
		website = "https://github.com/googlefonts/comfortaa",
	},
	-- Fedora's name.
	provides = { "aajohan-comfortaa-fonts" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/OTF/Comfortaa-Regular.otf" },
		hints = { dnf = "aajohan-comfortaa-fonts", apt = "fonts-comfortaa" },
	},
	tags = { "font", "opentype", "sans-serif" },
	sources = {
		{
			url = "https://github.com/googlefonts/comfortaa/archive/" .. commit .. ".tar.gz",
			name = "comfortaa-" .. commit .. ".tar.gz",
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

local src = "comfortaa-" .. commit

function package()
	sh.run(
		[[
		install -d "$ROOT/usr/share/fonts/OTF"
		install -m644 "$SRC"/fonts/OTF/*.otf "$SRC"/fonts/otf/*.otf "$ROOT/usr/share/fonts/OTF/"
		install -Dm644 "$PKGLUADIR/files/61-aajohan-comfortaa-fonts.conf" -t "$ROOT/usr/share/fontconfig/conf.avail"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/OFL.txt", "LICENSE")
end

function test()
	-- fontconfig reads the five weights; the configuration is available but
	-- not enabled.
	sh.run([[
		d="$ROOT/usr/share/fonts/OTF"
		for s in Light Regular Medium SemiBold Bold; do
			fc-query -f '%{family[0]}\n' "$d/Comfortaa-$s.otf" | grep -qxF 'Comfortaa'
		done
		test -f "$ROOT/usr/share/fontconfig/conf.avail/61-aajohan-comfortaa-fonts.conf"
		test ! -e "$ROOT/etc/fonts/conf.d/61-aajohan-comfortaa-fonts.conf"
	]])
	return true
end
