local version = ZOI.VERSION or "0.37"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The author's last release, from the Wayback Machine's copy of his site
-- (as Arch Linux fetches it; the site is gone) or Debian's identical
-- original tarball; the hash matches Gentoo's Manifest (sha512) and the
-- sha256 Arch Linux's PKGBUILD. Upstream signs nothing.
local sha512 =
	"6cd8fb9137238417544cf8754829a2d5296055d730ea62a8a025236baa79516190317d146401ff40cde73e1ee2c3c374a2ea01b2e5d24e149310bcabb8bfdce8"

-- Antiword converts Microsoft Word (97 to 2003, .doc) documents to plain
-- text, PostScript or PDF, as Arch Linux builds it, with Arch's patch
-- (patches/) for the buffer overflow in wordole.c (CVE-2014-8123), the
-- program in /usr/bin and its character maps and fonts in
-- /usr/share/antiword. KDE's file indexer (kfilemetadata) and file
-- managers' previews call it for .doc files.

metadata({
	name = "antiword",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A free MS Word reader",
	website = "https://web.archive.org/web/20221207132720/http://www.winfield.demon.nl",
	-- As Arch Linux.
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Adri van Os",
		website = "https://web.archive.org/web/20221207132720/http://www.winfield.demon.nl",
	},
	bins = { "antiword", "kantiword" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "antiword" },
		hints = { dnf = "antiword", pacman = "antiword", apt = "antiword" },
	},
	tags = { "c", "cli", "documents", "converter" },
	sources = {
		{
			url = {
				"https://web.archive.org/web/20221207132720/http://www.winfield.demon.nl/linux/antiword-"
					.. version
					.. ".tar.gz",
				"https://deb.debian.org/debian/pool/main/a/antiword/antiword_" .. version .. ".orig.tar.gz",
			},
			name = "antiword-" .. version .. ".tar.gz",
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
			-- kantiword is a shell script
			"zoi:@core/bash",
			"zoi:@core/glibc",
		},
	},
})

local src = "antiword-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/10_fix_buffer_overflow_wordole_c.patch"
			sed -i "s|GLOBAL_INSTALL_DIR =.*|GLOBAL_INSTALL_DIR = /usr/bin|g" "$SRC/Makefile.Linux"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	sh.run(
		[[make -C "$SRC" OPT="${CFLAGS:--O2} -DNDEBUG" LDFLAGS="${LDFLAGS:-}"]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" global_install
		install -Dm644 -t "$ROOT/usr/share/man/man1/" "$SRC/Docs/antiword.1"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/Docs/COPYING")
	zdoc(src .. "/Docs/ReadMe")
	zdoc(src .. "/Docs/FAQ")
end

function test()
	-- Upstream has no tests and ships no .doc file: the staged program
	-- finds its character maps in /usr/share/antiword (it lists them with
	-- -h) and rejects a file that is not a Word document.
	sh.run([[
		A="$ROOT/usr/bin/antiword"
		test -f "$ROOT/usr/share/antiword/8859-1.txt"
		test -f "$ROOT/usr/share/antiword/fontnames"
		out="$("$A" -h 2>&1 || true)"
		printf '%s\n' "$out" | grep -q 'Name: antiword'
		printf 'plain text\n' > not-a-doc.txt
		out="$(HOME="$PWD" ANTIWORDHOME="$ROOT/usr/share/antiword" "$A" not-a-doc.txt 2>&1 || true)"
		printf '%s\n' "$out" | grep -qi 'not a word document'
	]])
	return true
end
