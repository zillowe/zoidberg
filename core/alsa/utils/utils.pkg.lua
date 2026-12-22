local version = ZOI.VERSION or "1.2.16"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums for the same tarball.
local sha512 =
	"288c042f5acb8a7cf1b0a0c25327c74e0bce126124253bdb2d0dc2630b8bc80b5e5d694de97738d031377fd82d887db32af1c4b27c6d940357b318d0a3ef02cf"
-- ALSA Release Team (Package Signing Key v1), published by upstream as
-- https://www.alsa-project.org/files/pub/gpg-release-key-v1.txt and listed
-- by Arch Linux.
local signing_key = "F04DF50737AC1A884C4B3D718380596DA6E59C91"

-- As Rocky Linux's alsa-utils, alsa-ucm-utils, alsa-topology-utils and
-- alsa-utils-alsabat:
--   main:     the everyday tools (alsamixer, amixer, aplay, alsactl, ...),
--             the udev rule and units that restore the card state, and
--             Rocky's alsaunmute
--   ucm:      alsaucm, for the Use Case Manager
--   topology: alsatplg and its modules, for DSP topologies
--   bat:      alsabat, the basic audio tester (with FFTW)

metadata({
	name = "utils",
	repo = "core/alsa",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Advanced Linux Sound Architecture (ALSA) utilities",
	website = "https://www.alsa-project.org/",
	git = "https://github.com/alsa-project/alsa-utils",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		-- ALSA's maintainers.
		name = "Jaroslav Kysela, Takashi Iwai and the ALSA project",
		website = "https://www.alsa-project.org/",
	},
	sub_packages = { "main", "ucm", "topology", "bat" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"aconnect",
			"alsa-info.sh",
			"alsactl",
			"alsaloop",
			"alsamixer",
			"alsaunmute",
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
		ucm = { "alsaucm" },
		topology = { "alsatplg" },
		bat = { "alsabat", "alsabat-test.sh" },
	},
	sub_backup = {
		main = { "${usrroot}/etc/alsa/alsactl.conf" },
		ucm = {},
		topology = {},
		bat = {},
	},
	-- @core/alsa-utils before it moved here.
	replaces = { "@core/alsa-utils<=1.2.16" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "alsactl", "amixer" },
			hints = { dnf = "alsa-utils", pacman = "alsa-utils", apt = "alsa-utils" },
		},
		ucm = {
			commands = { "alsaucm" },
			hints = { dnf = "alsa-ucm-utils", pacman = "alsa-utils" },
		},
		topology = {
			commands = { "alsatplg" },
			hints = { dnf = "alsa-topology-utils", pacman = "alsa-utils" },
		},
		bat = {
			commands = { "alsabat" },
			hints = { dnf = "alsa-utils-alsabat", pacman = "alsa-utils" },
		},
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
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/docbook-xsl",
					-- alsabat
					"zoi:@core/fftw:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					-- alsaloop
					"zoi:@core/libsamplerate:dev",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pkgconf",
					-- rst2man, for the alsaucm and alsatplg man pages.
					"zoi:@core/python/docutils",
					"zoi:@core/sed",
					-- systemd's unit directory.
					"zoi:@core/systemd",
					-- for the alsactl_init man page.
					"zoi:@core/xmlto",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					-- alsactl init and the tools read the card setups.
					"zoi:@core/alsa/ucm-conf",
					-- alsa-info.sh
					"zoi:@core/bash",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/libsamplerate",
					"zoi:@core/ncurses",
					-- lspci and fuser, used by alsa-info.sh (as Arch Linux).
					"zoi:@core/pciutils",
					"zoi:@core/psmisc",
				},
			},
			ucm = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/alsa/ucm-conf",
					"zoi:@core/glibc",
				},
			},
			topology = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/alsa/topology-conf",
					"zoi:@core/glibc",
				},
			},
			bat = {
				required = {
					"zoi:@core/alsa/lib",
					-- alsabat-test.sh
					"zoi:@core/bash",
					"zoi:@core/fftw:libs",
					"zoi:@core/glibc",
				},
			},
		},
	},
})

local src = "alsa-utils-" .. version

function build()
	once.run("built", function()
		-- Options follow Arch Linux's PKGBUILD (without its autoreconf: the
		-- release tarball ships configure), with alsaloop and alsabat as
		-- Rocky Linux builds them.
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--disable-alsaconf",
			"--with-udev-rules-dir=/usr/lib/udev/rules.d",
			"--with-systemdsystemunitdir=/usr/lib/systemd/system",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- alsa-restore.service and alsa-state.service are enabled by upstream
	-- through sound.target.wants links, so the card state is restored (or,
	-- on a first boot without /var/lib/alsa/asound.state, initialised with
	-- unmuted default volumes by `alsactl init`) when a sound card appears.
	autotools.install(src)
	files.remove({ "usr/lib/alsa-topology/*.la" })

	if sub == "main" then
		files.remove({
			"usr/bin/alsaucm",
			"usr/share/man/man1/alsaucm.1",
			"usr/bin/alsatplg",
			"usr/share/man/man1/alsatplg.1",
			"usr/lib/alsa-topology",
			"usr/bin/alsabat",
			"usr/bin/alsabat-test.sh",
			"usr/share/man/man1/alsabat.1",
		})
		sh.run([[
			install -Dm644 "$PKGLUADIR/files/alsa-utils.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/alsa-utils.conf"
			install -Dm644 "$PKGLUADIR/files/alsactl.conf" "$ROOT/etc/alsa/alsactl.conf"
			install -Dm755 "$PKGLUADIR/files/alsaunmute" "$ROOT/usr/bin/alsaunmute"
			install -Dm644 "$PKGLUADIR/files/alsaunmute.1" "$ROOT/usr/share/man/man1/alsaunmute.1"
		]])
		zdoc(src .. "/README.md")
	elseif sub == "ucm" then
		files.keep({ "usr/bin/alsaucm", "usr/share/man/man1/alsaucm.1" })
	elseif sub == "topology" then
		files.keep({ "usr/bin/alsatplg", "usr/share/man/man1/alsatplg.1", "usr/lib/alsa-topology" })
	elseif sub == "bat" then
		files.keep({ "usr/bin/alsabat", "usr/bin/alsabat-test.sh", "usr/share/man/man1/alsabat.1" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then what restores the card state.
		main = [[
			make -C "$SRC" check
			"$ROOT/usr/bin/amixer" --version | grep -F "$VER"
			"$ROOT/usr/bin/alsactl" --version | grep -F "$VER"
			"$ROOT/usr/bin/alsaloop" --help >/dev/null
			test -f "$ROOT/usr/lib/systemd/system/alsa-restore.service"
			test -L "$ROOT/usr/lib/systemd/system/sound.target.wants/alsa-restore.service"
			test -f "$ROOT/usr/lib/udev/rules.d/90-alsa-restore.rules"
			test -d "$ROOT/usr/share/alsa/init"
			sh -n "$ROOT/usr/bin/alsaunmute"
		]],
		ucm = [["$ROOT/usr/bin/alsaucm" --version | grep -F "$VER"]],
		topology = [[
			"$ROOT/usr/bin/alsatplg" --version | grep -F "$VER"
			ls "$ROOT"/usr/lib/alsa-topology/libalsatplg_module_*.so
		]],
		bat = [["$ROOT/usr/bin/alsabat" --help >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
