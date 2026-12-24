local version = ZOI.VERSION or "1.2.4"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums for the same tarball.
local sha512 =
	"041f54744fe30fa94781968c89c77ab9073fc9a828014d07a0f7e0f11c4185ace6846d5d2a313fcca6e9cda6e4837fd6f62e883b0fdb0a4e30a8c18ba7b2e05d"
-- ALSA Release Team (Package Signing Key v1), listed by Arch Linux.
local signing_key = "F04DF50737AC1A884C4B3D718380596DA6E59C91"

-- As Arch Linux builds it: the firmware the kernel's sound drivers load from
-- /usr/lib/firmware (Echo Audio, Digigram, RME, Creative CA0132, AICA, ...)
-- and the firmware alsa-tools' loaders (@core/alsa/tools:firmware) upload,
-- in /usr/share/alsa/firmware. Without the files linux-firmware ships
-- (ctefx.bin, ctspeq.bin, ess, korg, sb16, yamaha) and the broken
-- turtlebeach links (as Arch Linux and Rocky Linux leave them out).
-- Firmware runs on the sound cards' DSPs, not on the CPU: it is not
-- stripped, and there is no debug sub-package.

metadata({
	name = "firmware",
	repo = "core/alsa",
	version = version,
	revision = "1",
	debug = { strip = "none" },
	description = "Firmware for ALSA sound card drivers and alsa-tools' loaders",
	website = "https://www.alsa-project.org/",
	git = "https://github.com/alsa-project/alsa-firmware",
	-- As Rocky Linux, which lists each file's licence in its spec.
	license = "GPL-1.0-or-later AND BSD-3-Clause AND GPL-2.0-or-later AND GPL-2.0-only AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The ALSA project and the sound card vendors",
		website = "https://www.alsa-project.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "firmware", "audio", "alsa", "sound", "hardware" },
	sources = {
		{
			url = "https://www.alsa-project.org/files/pub/firmware/alsa-firmware-" .. version .. ".tar.bz2",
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
				},
			},
		},
	},
})

local src = "alsa-firmware-" .. version

function build()
	once.run("built", function()
		-- As Arch Linux: the build files regenerated, and the firmware that
		-- has sources built from them.
		sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
		autotools.configure(src, { "--enable-buildfw", "--with-hotplug-dir=/usr/lib/firmware" })
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	sh.run([[
		cd "$ROOT/usr/lib/firmware"
		rm -r ctefx.bin ctspeq.bin ess korg sb16 yamaha turtlebeach
	]])
	sh.run(
		[[
		cd "$SRC"
		install -d "$ROOT/usr/share/doc/alsa-firmware"
		for d in hdsploader mixartloader pcxhrloader usx2yloader vxloader ca0132; do
			install -m644 "$d/README" "$ROOT/usr/share/doc/alsa-firmware/README.$d"
		done
		install -m644 aica/Dreamcast_sound.txt "$ROOT/usr/share/doc/alsa-firmware/"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/aica/license.txt")
	zlicense(src .. "/ca0132/creative.txt")
end

function test()
	sh.run([[
		ls "$ROOT"/usr/lib/firmware/ea/*.fw "$ROOT"/usr/lib/firmware/aica_firmware.bin >/dev/null
		# The loaders' firmware.
		ls "$ROOT"/usr/share/alsa/firmware/hdsploader "$ROOT"/usr/share/alsa/firmware/usx2yloader >/dev/null
		# What linux-firmware ships is not here.
		test ! -e "$ROOT/usr/lib/firmware/yamaha"
	]])
	return true
end
