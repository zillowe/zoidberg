-- The date of the snapshot of Android's font sources.
local version = ZOI.VERSION or "20121017"
local sh = REQUIRE("sh")
-- The Droid fonts have no release tarball: Android's sources carried them,
-- and they were retired there. This is the snapshot Arch Linux archives on
-- its sources server; the hash matches Arch Linux's sha256sums. No
-- signature is published.
local sha256 = "f068efec9e8201fe0d1be75b1a4751c98d14dc44267b2237f549403b2a8069e3"

-- Droid Sans, Droid Sans Mono, Droid Serif and the Droid script fonts
-- (Arabic, Armenian, Ethiopic, Georgian, Hebrew, Japanese, Tamil, Thai and
-- the CJK fallback), as Arch Linux packages them, in /usr/share/fonts/droid,
-- with Arch Linux's fontconfig files (files/65-droid-*.conf: they merge the
-- script fonts into the Droid Sans family and make the Droid families
-- preferred choices for sans-serif, serif, monospace and fantasy).
-- Difference from Arch Linux: the configurations are installed in
-- conf.avail but not enabled; enabled, they would put the Droid fonts ahead
-- of Noto (66-noto-*.conf) as the default families. Fedora ships a newer
-- snapshot (20200215) only in its own lookaside cache, with no published
-- upstream location. The tarball has no license text: the Apache License
-- 2.0 is in files/.

metadata({
	name = "ttf-droid",
	repo = "main/fonts",
	version = version,
	revision = "1",
	description = "General-purpose fonts released by Google as part of Android",
	website = "https://android.googlesource.com/platform/frameworks/base/+/refs/tags/android-4.4_r1/data/fonts",
	git = "https://android.googlesource.com/platform/frameworks/base",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steve Matteson (Ascender Corporation) for Google",
		website = "https://source.android.com/",
	},
	-- Fedora's name (its sub-packages are google-droid-sans-fonts, ...).
	provides = { "google-droid-fonts" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/fonts/droid/DroidSans.ttf" },
		hints = { dnf = "google-droid-sans-fonts", pacman = "ttf-droid", apt = "fonts-droid-fallback" },
	},
	tags = { "font", "truetype", "droid", "android" },
	sources = {
		{
			url = "https://sources.archlinux.org/other/packages/ttf-droid/ttf-droid-" .. version .. ".tar.xz",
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

local src = "google-droid-fonts-" .. version

function package()
	sh.run(
		[[
		install -Dm644 "$SRC"/*.ttf -t "$ROOT/usr/share/fonts/droid"
		install -Dm644 "$PKGLUADIR"/files/65-droid-*.conf -t "$ROOT/usr/share/fontconfig/conf.avail"
	]],
		{ SRC = src }
	)
	zlicense("${pkgluadir}/files/LICENSE.Apache-2.0")
end

function test()
	-- fontconfig reads the staged fonts; the configurations are available
	-- but not enabled.
	sh.run([[
		d="$ROOT/usr/share/fonts/droid"
		fc-query -f '%{family[0]}\n' "$d/DroidSans.ttf" | grep -qxF 'Droid Sans'
		fc-query -f '%{family[0]}\n' "$d/DroidSansMono.ttf" | grep -qxF 'Droid Sans Mono'
		ls "$d"/DroidSerif-*.ttf >/dev/null
		for c in kufi sans sans-mono serif; do
			test -f "$ROOT/usr/share/fontconfig/conf.avail/65-droid-$c.conf"
		done
		test ! -e "$ROOT/etc/fonts/conf.d"
	]])
	return true
end
