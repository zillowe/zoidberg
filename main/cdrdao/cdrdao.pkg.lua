local version = ZOI.VERSION or "1.3.0"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the sha256 is the digest
-- GitHub publishes for it. Upstream does not sign releases.
local sha256 = "b759f90e471311b2fc1e18cf8e872f300a8504ffa9fd8cd15d5f44b68c1cc092"

-- cdrdao, which records audio and data CDs in disk-at-once (DAO) mode (K3b
-- drives it), its TOC and CUE tools and gcdmaster, its GTK 4 front end, as
-- Arch Linux builds and splits them (LAME for toc2mp3; Ogg Vorbis, MP3 and
-- FLAC decoding through libvorbis, libmad and FLAC with libsamplerate).
-- Upstream has no tests; test() runs the staged tools.
--   main:      cdrdao, cue2toc, toc2cddb, toc2cdt, toc2cue, toc2mp3
--              [cdrdao]
--   gcdmaster: the GUI, its desktop entry, icons and MIME types [gcdmaster]

metadata({
	name = "cdrdao",
	repo = "main",
	version = version,
	revision = "1",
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
		main = { "cdrdao", "cue2toc", "toc2cddb", "toc2cdt", "toc2cue", "toc2mp3" },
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
			url = "https://github.com/cdrdao/cdrdao/releases/download/rel_"
				.. version:gsub("%.", "_")
				.. "/cdrdao-"
				.. version
				.. ".tar.bz2",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/flac:dev",
					"zoi:@core/gcc",
					"zoi:@core/glib2:dev",
					"zoi:@core/lame:dev",
					"zoi:@core/libsamplerate:dev",
					"zoi:@core/libvorbis:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/gnome/gtkmm-4.0:dev",
					"zoi:@main/gnome/libsigc-3.0:dev",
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
					"zoi:@core/flac:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/lame:libs",
					"zoi:@core/libsamplerate",
					"zoi:@core/libvorbis",
					"zoi:@main/libao",
					"zoi:@main/libmad",
				},
			},
			gcdmaster = {
				required = {
					"zoi:@core/flac:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsamplerate",
					"zoi:@core/libvorbis",
					"zoi:@main/cdrdao",
					"zoi:@main/gnome/cairomm-1.16",
					"zoi:@main/gnome/glibmm-2.68",
					"zoi:@main/gnome/gtkmm-4.0",
					"zoi:@main/gnome/libsigc-3.0",
					"zoi:@main/gnome/pangomm-2.48",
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
			"--with-flac-support",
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
			for b in cdrdao cue2toc toc2cddb toc2cdt toc2cue toc2mp3; do
				test -x "$ROOT/usr/bin/$b"
			done
			test ! -e "$ROOT/usr/bin/gcdmaster"
			readelf -d "$ROOT/usr/bin/toc2mp3" | grep -q 'libmp3lame'
			readelf -d "$ROOT/usr/bin/cdrdao" | grep -q 'libFLAC++'
			test -d "$ROOT/usr/share/cdrdao"
			printf 'FILE "a.wav" WAVE\n  TRACK 01 AUDIO\n    INDEX 01 00:00:00\n' > t.cue
			"$ROOT/usr/bin/cue2toc" -o t.toc t.cue
			grep -q 'a.wav' t.toc
			rm t.cue t.toc
		]],
		-- gcdmaster links gtkmm 4, and has its desktop entry.
		gcdmaster = [[
			test -x "$ROOT/usr/bin/gcdmaster"
			readelf -d "$ROOT/usr/bin/gcdmaster" | grep -q 'libgtkmm-4.0'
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
