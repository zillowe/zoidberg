local version = ZOI.VERSION or "2026.12.01"
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- GitHub's archive of upstream's monthly release tag; matches Alpine Linux's
-- sha512sums (Arch Linux checks out the same tag from git). Upstream
-- publishes no signature.
local sha512 =
	"51d7e4c3edae0d5a2cc30ceb478395377fc29e054d79d3be1a9a90b04f4bc65f3c55ba5acef4bba63d0f1d9c8c3b728bcda36b085bde0db7b16b51eb2dbc72d2"

-- As Arch Linux packages it: the hinted TrueType fonts of upstream's monthly
-- release (the fonts are data, built by upstream from their sources with
-- fontmake; Arch Linux and Alpine Linux install the same files), with Arch
-- Linux's fontconfig files (files/): Noto Sans and Noto Serif as the
-- sans-serif and serif fallbacks (66-*) and their generic families (46-*).
-- fontconfig's own 60-latin.conf already lists Noto Sans, Noto Serif and
-- Noto Sans Mono first, so with this package they are the default fonts.
-- The configurations are enabled with links in /etc/fonts/conf.d, where
-- Zoidberg's fontconfig keeps its links (Arch Linux uses conf.default).
-- Split as Arch Linux splits it:
--   main:  the regular widths and weights
--   extra: the condensed, semi- and extra- variants (noto-fonts-extra)

metadata({
	name = "noto-fonts",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "Google Noto TrueType fonts",
	website = "https://fonts.google.com/noto",
	git = "https://github.com/notofonts/notofonts.github.io",
	license = "OFL-1.1-no-RFN",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Google and the Noto Project authors",
		website = "https://notofonts.github.io/",
	},
	sub_packages = { "main", "extra" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		extra = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			files = { "/usr/share/fonts/noto/NotoSans-Regular.ttf" },
			hints = { dnf = "google-noto-sans-fonts", pacman = "noto-fonts" },
		},
		extra = {
			hints = { pacman = "noto-fonts-extra" },
		},
	},
	tags = { "font", "noto", "truetype" },
	sources = {
		{
			url = "https://github.com/notofonts/notofonts.github.io/archive/refs/tags/noto-monthly-release-"
				.. version
				.. ".tar.gz",
			name = "noto-fonts-" .. version .. ".tar.gz",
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
	runtime = {
		sub_packages = {
			main = {
				optional = {
					"zoi:@main/fonts/noto-fonts-cjk:CJK characters",
					"zoi:@main/fonts/noto-fonts-emoji: emoji",
					"zoi:@main/fonts/noto-fonts:extra:condensed, semi-bold and extra-light variants",
				},
			},
			extra = {
				required = {
					"zoi:@main/fonts/noto-fonts",
				},
			},
		},
	},
})

local src = "notofonts.github.io-noto-monthly-release-" .. version
-- What extra takes (Arch Linux's noto-fonts-extra).
local extra_files = {
	"usr/share/fonts/noto/Noto*-Condensed*",
	"usr/share/fonts/noto/Noto*-Semi*",
	"usr/share/fonts/noto/Noto*-Extra*",
}

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		install -d "$ROOT/usr/share/fonts/noto"
		install -m644 "$SRC"/fonts/*/hinted/ttf/*.tt[fc] "$ROOT/usr/share/fonts/noto/"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(extra_files)
		sh.run([[
			avail="$ROOT/usr/share/fontconfig/conf.avail"
			install -d "$avail" "$ROOT/etc/fonts/conf.d"
			for f in "$PKGLUADIR"/files/*.conf; do
				name="$(basename "$f")"
				install -m644 "$f" "$avail/$name"
				ln -s "../../../usr/share/fontconfig/conf.avail/$name" "$ROOT/etc/fonts/conf.d/$name"
			done
		]])
	elseif sub == "extra" then
		files.keep(extra_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- fontconfig reads the staged fonts and, with the staged
		-- configuration, picks Noto Sans and Noto Serif for the generic
		-- families.
		main = [[
			d="$ROOT/usr/share/fonts/noto"
			test -f "$d/NotoSans-Regular.ttf"
			test -f "$d/NotoSerif-Regular.ttf"
			test -f "$d/NotoSansMono-Regular.ttf"
			test ! -e "$d/NotoSans-Condensed.ttf"
			fc-query -f '%{family[0]}\n' "$d/NotoSans-Regular.ttf" | grep -qxF 'Noto Sans'
			for f in 46-noto-sans 46-noto-serif 66-noto-sans 66-noto-serif; do
				test "$(readlink -f "$ROOT/etc/fonts/conf.d/$f.conf")" = "$(readlink -f "$ROOT/usr/share/fontconfig/conf.avail/$f.conf")"
			done
			w="$(mktemp -d "$PWD/noto-test.XXXXXX")"
			cat > "$w/fonts.conf" <<-EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <dir>$d</dir>
  <cachedir>$w/cache</cachedir>
  <include>$ROOT/usr/share/fontconfig/conf.avail/66-noto-sans.conf</include>
  <include>$ROOT/usr/share/fontconfig/conf.avail/66-noto-serif.conf</include>
</fontconfig>
EOF
			test "$(FONTCONFIG_FILE="$w/fonts.conf" fc-match -f '%{family[0]}' sans-serif)" = "Noto Sans"
			test "$(FONTCONFIG_FILE="$w/fonts.conf" fc-match -f '%{family[0]}' serif)" = "Noto Serif"
			rm -rf "$w"
		]],
		extra = [[
			ls "$ROOT"/usr/share/fonts/noto/NotoSans-Condensed*.ttf >/dev/null
			test ! -e "$ROOT/usr/share/fonts/noto/NotoSans-Regular.ttf"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
