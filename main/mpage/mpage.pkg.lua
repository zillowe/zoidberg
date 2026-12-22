local version = ZOI.VERSION or "2.5.7"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512). Upstream signs nothing.
local sha512 =
	"e456e5daae7f6f395b34e5833baaeff74f5e00a0e61b780fcd600cdbe6455a9be8e0c9811ba21db167bea135de8e268fe4ede553e0a19630d5b854ec5620726b"

-- mpage prints several pages of text or PostScript on one sheet (2, 4 or
-- 8 up), as Fedora builds it (Arch Linux does not package it): Fedora's
-- patches (patches/) for the /usr prefix, Kanji support, the build flags
-- and prototypes current GCC requires, with its encodings in
-- /usr/share/mpage. The default paper stays upstream's A4 (Fedora's patch
-- switches it to Letter); -bLetter or the MPAGE environment variable
-- choose another.

metadata({
	name = "mpage",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A tool for printing multiple pages of text on each printed page",
	website = "https://www.mesa.nl/pub/mpage/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Marcel Mol",
		website = "https://www.mesa.nl/pub/mpage/",
	},
	bins = { "mpage" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mpage" },
		hints = { dnf = "mpage", apt = "mpage" },
	},
	tags = { "c", "cli", "printing", "postscript" },
	sources = {
		{
			url = "https://www.mesa.nl/pub/mpage/mpage-" .. version .. ".tgz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "mpage-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/mpage25-config.patch"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/mpage-2.5.7-fixdecl.patch"
			sed -i 's/^PAGESIZE=Letter$/PAGESIZE=A4/' "$SRC/Makefile"
			grep -q '^PAGESIZE=A4$' "$SRC/Makefile"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	sh.run(
		[[
		make -C "$SRC" RPM_OPT_FLAGS="${CFLAGS:--O2}" \
			BINDIR=/usr/bin LIBDIR=/usr/share MANDIR=/usr/share/man/man1
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		mkdir -p "$ROOT/usr/bin" "$ROOT/usr/share/mpage" "$ROOT/usr/share/man/man1"
		make -C "$SRC" PREFIX="$ROOT/usr" BINDIR="$ROOT/usr/bin" \
			LIBDIR="$ROOT/usr/share" MANDIR="$ROOT/usr/share/man/man1" install
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README")
	zdoc(src .. "/NEWS")
end

function test()
	-- Upstream has no tests: four lines of text printed 4-up to
	-- PostScript by the staged mpage, which finds its encodings in
	-- /usr/share/mpage.
	sh.run([[
		M="$ROOT/usr/bin/mpage"
		test -n "$(ls "$ROOT/usr/share/mpage")"
		printf 'one\ntwo\nthree\nfour\n' > t.txt
		"$M" -4 -c t.txt > t.ps
		head -c 4 t.ps | grep -q '%!PS'
		grep -q 'three' t.ps
		grep -aq '/usr/share/mpage' "$M"
	]])
	return true
end
