local version = ZOI.VERSION or "1.2.6"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- SourceForge's release tarball; the hash matches Fedora's sources file
-- (SHA512). Upstream does not sign releases.
local sha512 =
	"6f2f1ae4ed74c7b725777de0fb0895eb78639527647ec3dcb3d148e2b7f7ef3354e9cdb71eab8de97a8f815435ce8945bae85ac5a70e6a63493c792f3cf71988"

-- cdrdao, which records audio and data CDs in disk-at-once (DAO) mode (K3b
-- drives it), its TOC and CUE tools and gcdmaster, its GTK 3 front end, as
-- Arch Linux builds and splits them (LAME for toc2mp3, Ogg Vorbis and MP3
-- decoding through libao, libmad and libvorbis; gtkmm 3 for gcdmaster).
-- Upstream has no tests; test() runs the staged tools.
--   main:      cdrdao, cue2toc, toc2cddb, toc2cue, toc2mp3 [cdrdao]
--   gcdmaster: the GUI, its UI files, GSettings schema, desktop entry and
--              MIME types [gcdmaster]

metadata({
	name = "cdrdao",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Records audio/data CD-Rs in disk-at-once (DAO) mode",
	long_description = [[
cdrdao records audio and data CDs in one go (disc-at-once), with exact control over gaps, CD-Text and track marks. Gnome CD Master is its graphical program.

- Shows the audio of a disc as a waveform, to cut and arrange it
- Sets track marks and CD-Text
- Copies and records discs

On the command line, `cdrdao` records from a text file that describes the disc.
]],
	screenshots = {
		{ url = "https://a.fsdn.com/con/app/proj/cdrdao/screenshots/27496.jpg/max/max/1", caption = "Gnome CD Master" },
	},
	categories = { "media" },
	website = "https://cdrdao.sourceforge.net/",
	git = "https://github.com/cdrdao/cdrdao",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andreas Mueller and the cdrdao contributors",
		website = "https://cdrdao.sourceforge.net/",
	},
	sub_packages = { "main", "gcdmaster" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cdrdao", "cue2toc", "toc2cddb", "toc2cue", "toc2mp3" },
		gcdmaster = { "gcdmaster" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "cdrdao", "toc2cue" },
			hints = { dnf = "cdrdao", pacman = "cdrdao", apt = "cdrdao" },
		},
		gcdmaster = {
			commands = { "gcdmaster" },
			hints = { dnf = "cdrdao-gcdmaster", pacman = "gcdmaster", apt = "gcdmaster" },
		},
	},
	tags = { "cd-burning", "audio-cd", "cli" },
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/cdrdao/cdrdao-" .. version .. ".tar.bz2",
				"https://src.fedoraproject.org/repo/pkgs/rpms/cdrdao/cdrdao-" .. version .. ".tar.bz2/sha512/"
					.. sha512
					.. "/cdrdao-"
					.. version
					.. ".tar.bz2",
			},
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
					"zoi:@core/glib2:devel",
					"zoi:@core/lame:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/gnome/gtkmm-3.0:dev",
					"zoi:@main/gnome/libsigc-2.0:dev",
					"zoi:@main/libao:dev",
					"zoi:@main/libmad:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/lame:libs",
					"zoi:@core/libvorbis",
					"zoi:@main/libao",
					"zoi:@main/libmad",
				},
			},
			gcdmaster = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libvorbis",
					"zoi:@main/cdrdao",
					"zoi:@main/dconf",
					"zoi:@main/gnome/atkmm-1.6",
					"zoi:@main/gnome/cairomm-1.0",
					"zoi:@main/gnome/glibmm-2.4",
					"zoi:@main/gnome/gtk3",
					"zoi:@main/gnome/gtkmm-3.0",
					"zoi:@main/gnome/libsigc-2.0",
					"zoi:@main/gnome/pangomm-1.4",
					"zoi:@main/libao",
					"zoi:@main/libmad",
				},
			},
		},
	},
})

local src = "cdrdao-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--mandir=/usr/share/man",
			"--sysconfdir=/etc",
			"--with-lame",
			"--with-ogg-support",
			"--with-mp3-support",
			"--with-gcdmaster",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		-- As Arch Linux: everything, then gcdmaster's files taken out
		-- again (and the directories that leaves empty).
		autotools.install(src)
		sh.run(
			[[
			make -C "$SRC/gcdmaster" DESTDIR="$ROOT" uninstall
			find "$ROOT" -mindepth 1 -type d -empty -delete
		]],
			{ SRC = src }
		)
	elseif sub == "gcdmaster" then
		autotools.install(src .. "/gcdmaster")
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged tools: a CUE sheet converted to a TOC file.
		main = [[
			for b in cdrdao cue2toc toc2cddb toc2cue toc2mp3; do
				test -x "$ROOT/usr/bin/$b"
			done
			test ! -e "$ROOT/usr/bin/gcdmaster"
			readelf -d "$ROOT/usr/bin/toc2mp3" | grep -q 'libmp3lame'
			test -d "$ROOT/usr/share/cdrdao"
			printf 'FILE "a.wav" WAVE\n  TRACK 01 AUDIO\n    INDEX 01 00:00:00\n' > t.cue
			"$ROOT/usr/bin/cue2toc" -o t.toc t.cue
			grep -q 'a.wav' t.toc
			rm t.cue t.toc
		]],
		-- gcdmaster links gtkmm 3, and its schema and desktop entry are
		-- valid.
		gcdmaster = [[
			test -x "$ROOT/usr/bin/gcdmaster"
			readelf -d "$ROOT/usr/bin/gcdmaster" | grep -q 'libgtkmm-3.0'
			test -d "$ROOT/usr/share/gcdmaster/glade"
			glib-compile-schemas --strict --dry-run "$ROOT/usr/share/glib-2.0/schemas"
			grep -q '^Exec=gcdmaster' "$ROOT/usr/share/applications/gcdmaster.desktop"
			test -f "$ROOT/usr/share/mime/packages/gcdmaster.xml"
			ls "$ROOT"/usr/share/man/man1/gcdmaster.1* >/dev/null
			test ! -e "$ROOT/usr/bin/cdrdao"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
