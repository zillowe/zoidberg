local version = ZOI.VERSION or "1.2.16"
-- Matches Arch Linux's sha512sums for the same tarball.
local sha512 =
	"288c042f5acb8a7cf1b0a0c25327c74e0bce126124253bdb2d0dc2630b8bc80b5e5d694de97738d031377fd82d887db32af1c4b27c6d940357b318d0a3ef02cf"
-- ALSA Release Team (Package Signing Key v1), published by upstream as
-- https://www.alsa-project.org/files/pub/gpg-release-key-v1.txt and listed
-- by Arch Linux.
local signing_key = "F04DF50737AC1A884C4B3D718380596DA6E59C91"

metadata({
	name = "alsa-utils",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Advanced Linux Sound Architecture - Utilities",
	website = "https://www.alsa-project.org/",
	git = "https://github.com/alsa-project/alsa-utils",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The ALSA project",
		website = "https://www.alsa-project.org/",
	},
	bins = {
		"aconnect",
		"alsa-info.sh",
		"alsactl",
		"alsamixer",
		"alsatplg",
		"alsaucm",
		"amidi",
		"amixer",
		"aplay",
		"aplaymidi",
		"aplaymidi2",
		"arecord",
		"arecordmidi",
		"arecordmidi2",
		"aseqdump",
		"aseqnet",
		"aseqsend",
		"axfer",
		"iecset",
		"nhlt-dmic-info",
		"speaker-test",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "alsactl", "amixer" },
		hints = { dnf = "alsa-utils", pacman = "alsa-utils" },
	},
	tags = { "c", "cli", "audio", "alsa", "sound" },
	sources = {
		{
			url = "https://www.alsa-project.org/files/pub/utils/alsa-utils-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa-lib",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pkgconf",
					-- rst2man, for the alsaucm and alsatplg man pages.
					"zoi:@core/python/docutils",
					"zoi:@core/sed",
					-- for the alsactl_init man page.
					"zoi:@core/xmlto",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/alsa-lib",
			-- alsa-info.sh
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
			-- lspci and fuser, used by alsa-info.sh (as Arch Linux).
			"zoi:@core/pciutils",
			"zoi:@core/psmisc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Options follow Arch Linux's PKGBUILD (without its autoreconf: the
	-- release tarball ships configure), except that alsabat (needs FFTW)
	-- and alsaloop (needs libsamplerate) are not built: Zoidberg packages
	-- neither library.
	cmd(
		[[
		cd "alsa-utils-$VER"
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--disable-alsaconf \
			--disable-bat \
			--disable-alsaloop \
			--with-udev-rules-dir=/usr/lib/udev/rules.d \
			--with-systemdsystemunitdir=/usr/lib/systemd/system
		# As Arch Linux: prevent excessive overlinking due to libtool.
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- alsa-restore.service and alsa-state.service are enabled by upstream
	-- through sound.target.wants links, so the card state is restored (or,
	-- on a first boot without /var/lib/alsa/asound.state, initialised with
	-- unmuted default volumes by `alsactl init`) when a sound card appears.
	cmd(
		[[
		make -C "alsa-utils-$VER" DESTDIR="$ROOT" install
		install -vDm644 "$PKGLUADIR/files/alsa-utils.tmpfiles" \
			"$ROOT/usr/lib/tmpfiles.d/alsa-utils.conf"
	]],
		opts
	)

	local src = "alsa-utils-" .. version
	zdoc(src .. "/README.md")
	zlicense(src .. "/COPYING")
end

function test()
	cmd(
		[[
		make -C "alsa-utils-$VER" check
		"$ROOT/usr/bin/amixer" --version | grep -F "$VER"
		"$ROOT/usr/bin/alsactl" --version | grep -F "$VER"
		test -f "$ROOT/usr/lib/systemd/system/alsa-restore.service"
		test -L "$ROOT/usr/lib/systemd/system/sound.target.wants/alsa-restore.service"
		test -f "$ROOT/usr/lib/udev/rules.d/90-alsa-restore.rules"
		test -d "$ROOT/usr/share/alsa/init"
	]],
		opts
	)
	return true
end
