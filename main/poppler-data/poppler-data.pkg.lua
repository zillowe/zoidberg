local version = ZOI.VERSION or "0.4.12"
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD,
-- Fedora's sources file and Gentoo's Manifest (sha512). Upstream publishes
-- no signature.
local sha512 =
	"75f201e4c586ba47eb9a48a33ef6663fe353d0694b602feb7db282d73da7f0daffb0ff7e18e4a6cb40324305efa2413df562666939f4214e2dfd7ff00288f3de"
-- The extra Identity CMaps Arch Linux adds for Ghostscript (FS#76416), from
-- Gentoo's distfiles; the hash matches Gentoo's Manifest (sha512) and the
-- file is the one Arch Linux's sha256sums pin.
local extra_version = "0.4.11-2"
local extra_sha512 =
	"3e43bc37b1a9affe4fabf68c3ea3490cbae0892286b3fd01f60f2fd232da68bc863fe0b058821d7d2e4ac4d7427b0ab02f8374abeba2cad704d578a155f46885"

-- Encoding data (CMaps, CID-to-Unicode maps and name-to-Unicode tables)
-- that poppler needs for CJK and Cyrillic PDFs, installed as Arch Linux
-- installs it: with the extra Identity CMaps and the links of every CMap in
-- /usr/share/poppler/cMap (FS#76565), which Ghostscript reads.

metadata({
	name = "poppler-data",
	repo = "main",
	version = version,
	revision = "1",
	description = "Encoding data for the poppler PDF rendering library",
	website = "https://poppler.freedesktop.org/",
	git = "https://gitlab.freedesktop.org/poppler/poppler-data",
	license = "(GPL-2.0-only OR GPL-3.0-only) AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Adobe Systems and the poppler contributors",
		website = "https://poppler.freedesktop.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "data", "pdf", "cmap", "fonts" },
	sources = {
		{
			url = "https://poppler.freedesktop.org/poppler-data-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://dev.gentoo.org/~sam/distfiles/app-text/poppler-data/poppler-data-"
				.. extra_version
				.. "-extra.tar.xz",
			sha512 = extra_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
				},
			},
		},
	},
})

local src = "poppler-data-" .. version
local extra = "poppler-data-" .. extra_version .. "-extra"

function package()
	sh.run(
		[[
		make -C "$SRC" prefix=/usr DESTDIR="$ROOT" install
		cp "$EXTRA"/Identity-* "$ROOT/usr/share/poppler/cMap/"
		cd "$ROOT/usr/share/poppler/cMap"
		find ../cMap -mindepth 2 -type f -exec ln -s {} . \;
	]],
		{ SRC = src, EXTRA = extra }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.adobe")
	zlicense(src .. "/COPYING.gpl2")
end

function test()
	-- No test suite: the staged data, the extra CMaps and the links.
	sh.run([[
		d="$ROOT/usr/share/poppler"
		test -f "$d/cMap/Adobe-Japan1/90ms-RKSJ-H"
		test -L "$d/cMap/90ms-RKSJ-H"
		test -f "$d/cMap/Identity-H"
		test -f "$d/cidToUnicode/Adobe-GB1"
		test -f "$d/nameToUnicode/Bulgarian"
		test "$(pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion poppler-data)" = "$VER"
	]], { VER = version })
	return true
end
