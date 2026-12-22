local version = ZOI.VERSION or "1.1.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums.
local sha512 =
	"ae912e120847954f5756193cc8860f50ada6c79bb3ba44f7f0cd1913b13aeed7885e140282cb47989a93fae0a0e8cedebe9a2420f65b1936b40192dc7d208427"
-- Upstream signs the release with 4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E
-- (Alan Coopersmith's earlier key, listed by Arch Linux), but it is a DSA-1024
-- key bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's
-- standard policy) rejects; the pinned hash is the trust anchor.

-- As Arch Linux's xorg-fonts-encodings: the font encoding tables (*.enc.gz)
-- that libfontenc maps glyphs with, in /usr/share/fonts/encodings (font-util's
-- font root), with their encodings.dir indexes written by mkfontscale.

metadata({
	name = "fonts-encodings",
	repo = "core/xorg",
	version = version,
	revision = "1",
	description = "X.Org font encoding files",
	website = "https://gitlab.freedesktop.org/xorg/font/encodings",
	git = "https://gitlab.freedesktop.org/xorg/font/encodings",
	-- COPYING: "The XFree86/Xorg encoding files are in the public domain."
	license = "LicenseRef-scancode-public-domain",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "x11", "xorg", "font", "data" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/font/encodings-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/font-util",
					"zoi:@core/xorg/mkfontscale",
					"zoi:@core/xorg/util-macros",
				},
			},
		},
	},
})

local src = "encodings-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	-- As Arch Linux: the indexes, written against the installed paths.
	sh.run([[
		cd "$ROOT/usr/share/fonts/encodings/large"
		mkfontscale -b -s -l -n -r -p /usr/share/fonts/encodings/large -e . .
		cd "$ROOT/usr/share/fonts/encodings"
		mkfontscale -b -s -l -n -r -p /usr/share/fonts/encodings -e . -e large .
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream has no tests; the indexes name the installed (compressed)
	-- files.
	sh.run([[
		d="$ROOT/usr/share/fonts/encodings"
		test -f "$d/iso8859-13.enc.gz"
		ls "$d"/large/*.enc.gz >/dev/null
		grep -q ' /usr/share/fonts/encodings/iso8859-13\.enc\.gz$' "$d/encodings.dir"
		grep -q ' /usr/share/fonts/encodings/large/.*\.enc\.gz$' "$d/encodings.dir"
		grep -q ' /usr/share/fonts/encodings/large/.*\.enc\.gz$' "$d/large/encodings.dir"
	]])
	return true
end
