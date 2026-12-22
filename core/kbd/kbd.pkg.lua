local version = ZOI.VERSION or "2.10.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"1b7f55f0a1b34d9b6b4237a1ff3e10eedf4bdebe50e906a7acdea48f85b3c455e72737127491a0c494388b999797aa65411b20b44c3f5612fdeee4d8289f937c"
-- Release signing key (Alexey Gladkov), from keyserver.ubuntu.com.
local signing_key = "7F2A3D07298149A0793C9A4EA45ABA544CFFD434"

-- As Arch Linux builds it, with vlock and the optional programs. Upstream's
-- tests are disabled, as in Arch (they need a console); test() compiles a
-- keymap with the staged loadkeys instead.

metadata({
	name = "kbd",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Keytable files and keyboard utilities",
	website = "https://kbd-project.org",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexey Gladkov",
		website = "https://kbd-project.org",
	},
	bins = {
		"chvt",
		"clrunimap",
		"deallocvt",
		"dumpkeys",
		"fgconsole",
		"getkeycodes",
		"getunimap",
		"kbd_mode",
		"kbdinfo",
		"kbdrate",
		"loadkeys",
		"loadunimap",
		"mapscrn",
		"openvt",
		"outpsfheader",
		"psfaddtable",
		"psfgettable",
		"psfstriptable",
		"psfxtable",
		"resizecons",
		"screendump",
		"setfont",
		"setkeycodes",
		"setleds",
		"setlogcons",
		"setmetamode",
		"setpalette",
		"setvesablank",
		"setvtrgb",
		"showconsolefont",
		"showkey",
		"spawn_console",
		"spawn_login",
		"unicode_start",
		"unicode_stop",
		"vlock",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kbdinfo" },
		hints = { dnf = "kbd", pacman = "kbd" },
	},
	backup = {
		"${usrroot}/etc/pam.d/vlock",
	},
	tags = { "c", "cli", "keyboard", "console" },
	sources = {
		{
			url = {
				"https://cdn.kernel.org/pub/linux/utils/kbd/kbd-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/linux/utils/kbd/kbd-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/linux/utils/kbd/kbd-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://cdn.kernel.org/pub/linux/utils/kbd/kbd-" .. version .. ".tar.sign",
				"https://www.kernel.org/pub/linux/utils/kbd/kbd-" .. version .. ".tar.sign",
				"https://mirrors.kernel.org/pub/linux/utils/kbd/kbd-" .. version .. ".tar.sign",
			},
			sig_decompressed = true,
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- Headers for kbd's dlopen()ed decompressors. Configure
					-- enables bzip2 whenever libbz2 links, so bzlib.h must exist.
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- Keymaps and fonts are installed gzipped; without zlib, kbd
			-- decompresses them by running `gzip -d -c`.
			"zoi:@core/gzip",
			"zoi:@core/pam",
		},
	},
})

local src = "kbd-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# Rename keymaps that share a name with another one: loadkeys loads
			# the first match for a bare name (same renames as Arch, FS#13837).
			mv data/keymaps/i386/qwertz/cz.map data/keymaps/i386/qwertz/cz-qwertz.map
			mv data/keymaps/i386/olpc/es.map data/keymaps/i386/olpc/es-olpc.map
			mv data/keymaps/i386/olpc/pt.map data/keymaps/i386/olpc/pt-olpc.map
			mv data/keymaps/i386/fgGIod/trf.map data/keymaps/i386/fgGIod/trf-fgGIod.map
			mv data/keymaps/i386/colemak/en-latin9.map data/keymaps/i386/colemak/colemak.map
			# euro2: AltGr+E gives the euro sign, not the generic currency
			# sign (Arch Linux's patch).
			patch -Np1 -i "$PKGLUADIR/patches/fix-euro2.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options.
	sh.run(
		[[
		cd "$SRC"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--datadir=/usr/share/kbd \
			--mandir=/usr/share/man \
			--enable-optional-progs \
			--disable-tests
		make -j"$(nproc)" KEYCODES_PROGS=yes RESIZECONS_PROGS=yes
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		make KEYCODES_PROGS=yes RESIZECONS_PROGS=yes DESTDIR="$ROOT" install
		# Plain pam_unix stack for vlock (as Arch) instead of upstream's
		# file, which has no session entry.
		install -Dm644 "$PKGLUADIR/files/vlock.pam" "$ROOT/etc/pam.d/vlock"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Loading a keymap or font needs a console. Here: the staged loadkeys
	-- compiles a keymap to the kernel's binary format, the renamed keymaps
	-- and the fonts are there.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		L="$ROOT/usr/bin/loadkeys"
		"$L" --version 2>&1 | grep -qF "$VER"
		K="$ROOT/usr/share/kbd/keymaps/i386"
		ls "$K"/qwerty/us.map* "$K"/qwertz/cz-qwertz.map* "$K"/colemak/colemak.map* >/dev/null
		if ls "$K"/qwertz/cz.map* >/dev/null 2>&1; then exit 1; fi
		w="$(mktemp -d "$PWD/kbd-test.XXXXXX")"
		printf 'keymaps 0-1\nkeycode 30 = a A\nkeycode 48 = b B\n' > "$w/t.map"
		"$L" -b "$w/t.map" > "$w/t.bmap"
		test "$(head -c 7 "$w/t.bmap")" = bkeymap
		rm -rf "$w"
		ls "$ROOT"/usr/share/kbd/consolefonts/ter-v16n.psf* >/dev/null 2>&1 ||
			ls "$ROOT"/usr/share/kbd/consolefonts/default8x16.psfu* >/dev/null
		test -f "$ROOT/etc/pam.d/vlock"
	]],
		{ VER = version }
	)
	return true
end
