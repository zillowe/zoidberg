local version = ZOI.VERSION or "20200910"
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; matches Arch Linux's and Alpine
-- Linux's sha512sums. Upstream publishes no signature.
local sha512 =
	"71fb27baadf5abc4ff624cdede02038681acd5fffdc728a5b2e7808713b80cb2f2174f90a1862e69d390c4434c49d5167ab095100032fa3ba80b586eb8ae51d1"

-- As Arch Linux packages it: the URW++ base 35 fonts (metric-compatible with
-- the PostScript standard fonts; Ghostscript and the PDF viewers use them) as
-- OpenType in /usr/share/fonts/gsfonts, their AppStream metadata, and their
-- fontconfig files as 69-*.conf, enabled, with the upstream commit Arch
-- applies (patches/): no generic "fantasy" alias for D050000L. The
-- configurations are enabled with links in /etc/fonts/conf.d, where
-- Zoidberg's fontconfig keeps its links (Arch Linux uses conf.default).

metadata({
	name = "gsfonts",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "(URW)++ base 35 font set",
	website = "https://github.com/ArtifexSoftware/urw-base35-fonts",
	git = "https://github.com/ArtifexSoftware/urw-base35-fonts",
	license = "AGPL-3.0-only WITH PS-or-PDF-font-exception-20170817",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "(URW)++ and Artifex Software",
		website = "https://github.com/ArtifexSoftware/urw-base35-fonts",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/gsfonts/NimbusSans-Regular.otf" },
		hints = { dnf = "urw-base35-fonts", pacman = "gsfonts" },
	},
	tags = { "font", "opentype", "postscript", "ghostscript" },
	sources = {
		{
			url = "https://github.com/ArtifexSoftware/urw-base35-fonts/archive/"
				.. version
				.. "/urw-base35-fonts-"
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
					"zoi:@core/patch",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/fontconfig",
		},
	},
})

local src = "urw-base35-fonts-" .. version

function prepare()
	sh.run(
		[[
		cd "$SRC"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		install -d "$ROOT/usr/share/fonts/gsfonts" "$ROOT/usr/share/metainfo"
		install -m644 "$SRC"/fonts/*.otf "$ROOT/usr/share/fonts/gsfonts/"
		install -m644 "$SRC"/appstream/*.xml "$ROOT/usr/share/metainfo/"
		avail="$ROOT/usr/share/fontconfig/conf.avail"
		install -d "$avail" "$ROOT/etc/fonts/conf.d"
		for f in "$SRC"/fontconfig/*.conf; do
			name="69-$(basename "$f")"
			install -m644 "$f" "$avail/$name"
			ln -s "../../../usr/share/fontconfig/conf.avail/$name" "$ROOT/etc/fonts/conf.d/$name"
		done
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- fontconfig reads the staged fonts; the 35 faces and their linked
	-- configurations are there, without the dropped alias.
	sh.run([[
		d="$ROOT/usr/share/fonts/gsfonts"
		fc-query -f '%{family[0]}\n' "$d/NimbusSans-Regular.otf" | grep -qxF 'Nimbus Sans'
		test "$(ls "$d"/*.otf | wc -l)" -eq 35
		test -L "$ROOT/etc/fonts/conf.d/69-urw-nimbus-sans.conf"
		! grep -q '<family>fantasy</family>' "$ROOT/usr/share/fontconfig/conf.avail/69-urw-d050000l.conf"
	]])
	return true
end
