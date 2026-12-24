local version = ZOI.VERSION or "0.95"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Debian's original tarball of upstream's release: upstream serves it
-- over plain http only (ftp.wagner.pp.ru, the URL Arch Linux, Fedora and
-- Alpine Linux use), Debian's archive over https. The sha256 is the one
-- Debian's signed catdoc_0.95-6.dsc lists. Upstream signs nothing.
local sha256 = "0d6ef66ff18d93915e62d77845194ba92bf49b60305c51f866a6f55421e37a79"

-- catdoc, xls2csv and catppt extract the text of Microsoft Word (.doc),
-- Excel (.xls), PowerPoint (.ppt) and RTF files, with their character set
-- conversion tables, as Arch Linux builds them, with Arch's two upstream
-- fixes for Excel boolean and error cells (patches/) and the wordview Tk
-- viewer (it runs with @core/tk, an optional dependency). KDE's file
-- indexer and Ark's previews use it.

metadata({
	name = "catdoc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A converter of Microsoft Word, Excel, PowerPoint and RTF files to text",
	website = "https://www.wagner.pp.ru/~vitus/software/catdoc/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Victor Wagner",
		website = "https://www.wagner.pp.ru/~vitus/software/catdoc/",
	},
	bins = { "catdoc", "catppt", "xls2csv", "wordview" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "catdoc", "xls2csv", "catppt" },
		hints = { dnf = "catdoc", pacman = "catdoc", apt = "catdoc" },
	},
	tags = { "c", "cli", "documents", "converter" },
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/c/catdoc/catdoc_" .. version .. ".orig.tar.gz",
			name = "catdoc-" .. version .. ".tar.gz",
			sha256 = sha256,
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
		optional = {
			"zoi:@core/tk:for the wordview viewer",
		},
	},
})

local src = "catdoc-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-read-boolean-values.patch"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0002-explicit-errors.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	autotools.configure(src, { "--with-wish=/usr/bin/wish" })
	-- As Arch Linux: one job (the build is not parallel-safe).
	sh.run([[make -C "$SRC"]], { SRC = src })
end

function package()
	sh.run(
		[[
		install -d "$ROOT/usr/share/man/man1"
		make -C "$SRC" installroot="$ROOT" mandir=/usr/share/man install
		install -vDm644 -t "$ROOT/usr/share/man/man1" "$SRC"/doc/*.1
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test()
	-- Upstream has no tests: an RTF document converted to text with the
	-- staged catdoc and its character maps, and the other programs and
	-- the wordview script in place.
	sh.run(
		[[
		B="$ROOT/usr/bin"
		mkdir home
		export HOME="$PWD/home"
		printf 'charset_path=%s\nmap_path=%s\n' "$ROOT/usr/share/catdoc" "$ROOT/usr/share/catdoc" > "$HOME/.catdocrc"
		"$B/catdoc" -V 2>&1 | grep -F "$VER"
		printf '{\\rtf1\\ansi{\\fonttbl\\f0\\fswiss Helvetica;}\\f0 Hello Zoi\\par}\n' > t.rtf
		"$B/catdoc" -d utf-8 t.rtf | grep -q 'Hello Zoi'
		test -x "$B/xls2csv"
		test -x "$B/catppt"
		head -n 3 "$B/wordview" | grep -q 'wish'
		ls "$ROOT"/usr/share/catdoc/*.txt >/dev/null
	]],
		{ VER = version }
	)
	return true
end
