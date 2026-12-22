local version = ZOI.VERSION or "1.2.16.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums for the same tarball.
local sha512 =
	"2ddc5eef7fafe73ba6d8e4f79640a5aaa6e27aac2c77075fda9ee8ae61727bddfcda661e257057d8cf2f1647897d33153703f9ba913574ae7f1fbec53db3fa22"
-- ALSA Release Team (Package Signing Key v1), published by upstream as
-- https://www.alsa-project.org/files/pub/gpg-release-key-v1.txt and listed
-- by Arch Linux.
local signing_key = "F04DF50737AC1A884C4B3D718380596DA6E59C91"

-- As Rocky Linux's alsa-lib and alsa-lib-devel:
--   main: libasound and libatopology, the configuration, aserver and the
--         modprobe rule loading the sequencer with a sound card
--   dev:  headers, the .so links, pkg-config files, alsa.m4 and the API
--         documentation
-- The UCM and topology configurations are their own packages, from their own
-- releases (@core/alsa/ucm-conf, @core/alsa/topology-conf).

metadata({
	name = "lib",
	repo = "core/alsa",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "The Advanced Linux Sound Architecture (ALSA) library",
	website = "https://www.alsa-project.org/",
	git = "https://github.com/alsa-project/alsa-lib",
	license = "LGPL-2.1-or-later",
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
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "aserver" },
		dev = {},
	},
	sub_provides = {
		main = { "libasound.so", "libatopology.so" },
		dev = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/asound.conf" },
		dev = {},
	},
	-- @core/alsa-lib before it moved here.
	replaces = { "@core/alsa-lib<=1.2.16.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libasound.so.2", "libatopology.so.2" },
			hints = { dnf = "alsa-lib", pacman = "alsa-lib", apt = "libasound2t64" },
		},
	},
	tags = { "c", "library", "audio", "alsa", "sound" },
	sources = {
		{
			url = "https://www.alsa-project.org/files/pub/lib/alsa-lib-" .. version .. ".tar.bz2",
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
					-- the API documentation (make doc)
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					-- pkg-config, for the check in test().
					"zoi:@core/pkgconf",
					"zoi:@core/sed",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			-- As Arch Linux: the UCM and topology configurations are read
			-- at run time (alsactl init, for one, sets cards up from UCM).
			main = {
				required = {
					"zoi:@core/alsa/topology-conf",
					"zoi:@core/alsa/ucm-conf",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/alsa/lib",
				},
			},
		},
	},
})

local src = "alsa-lib-" .. version

function prepare()
	once.run("prepared", function()
		-- Rocky Linux's: dmix and dsnoop share their buffers with their
		-- owner only (0600), not with the audio group. A sound server
		-- (PipeWire, PulseAudio) is what shares a card between users.
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-ipc-perm-owner-only.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- LTO needs -flto-partition=none
		-- (https://github.com/alsa-project/alsa-lib/issues/110), added
		-- only when the build flags turn LTO on. As Rocky Linux, without
		-- the aload devices (an OSS-era loader); as Arch Linux, without
		-- debug asserts; and without the experimental Python mixer.
		sh.run([[
			case " ${CFLAGS:-} " in
				*" -flto"*) echo "-flto-partition=none" > .lto-cflags ;;
				*) : > .lto-cflags ;;
			esac
		]])
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-} $(cat .lto-cflags)"
			cd "$SRC"
			./configure --prefix=/usr --without-debug --disable-aload --disable-python
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
		autotools.make(src)
		sh.run([[make -C "$SRC" doc]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	-- No libtool archives; Rocky Linux keeps only sys/asoundlib.h of the
	-- two copies of the compatibility header.
	files.remove({ "usr/lib/*.la", "usr/include/asoundlib.h" })

	if sub == "main" then
		files.remove({ "usr/include", "usr/lib/libasound.so", "usr/lib/libatopology.so", "usr/lib/pkgconfig", "usr/share/aclocal" })
		-- An empty global configuration to fill in, and the modprobe rule
		-- that loads the sequencer with a card (Rocky Linux's). The OSS
		-- emulation rule is documentation: copied into /etc/modprobe.d, it
		-- turns that emulation on.
		sh.run([[
			install -Dm644 "$PKGLUADIR/files/asound.conf" "$ROOT/etc/asound.conf"
			install -Dm644 "$PKGLUADIR/files/modprobe-dist-alsa.conf" "$ROOT/usr/lib/modprobe.d/dist-alsa.conf"
			install -Dm644 "$PKGLUADIR/files/modprobe-dist-oss.conf" "$ROOT/usr/share/doc/alsa-lib/modprobe-dist-oss.conf"
		]])
		zdoc(src .. "/doc/asoundrc.txt")
	elseif sub == "dev" then
		files.keep({
			"usr/include",
			"usr/lib/libasound.so",
			"usr/lib/libatopology.so",
			"usr/lib/pkgconfig",
			"usr/share/aclocal",
		})
		sh.run(
			[[
			install -d "$ROOT/usr/share/doc/alsa-lib"
			cp -r "$SRC/doc/doxygen/html" "$ROOT/usr/share/doc/alsa-lib/html"
		]],
			{ SRC = src }
		)
		zdoc(src .. "/TODO")
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite (as Arch Linux's check()) with the
		-- just-built library, then the staged files.
		sh.run(
			[[
			LD_LIBRARY_PATH="$PWD/$SRC/src/.libs" make -C "$SRC" check
			test -e "$ROOT/usr/lib/libasound.so.2"
			test -e "$ROOT/usr/lib/libatopology.so.2"
			test -f "$ROOT/usr/share/alsa/alsa.conf"
			grep -q '^defaults.pcm.ipc_perm 0600' "$ROOT/usr/share/alsa/alsa.conf"
		]],
			{ SRC = src }
		)
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/alsa/asoundlib.h"
			test -f "$ROOT/usr/include/sys/asoundlib.h"
			test -f "$ROOT/usr/share/doc/alsa-lib/html/index.html"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" alsa alsa-topology
		]])
	end
	return true
end
