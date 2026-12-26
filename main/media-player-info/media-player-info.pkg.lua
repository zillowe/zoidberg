local version = ZOI.VERSION or "26"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the 26 tag; the hash matches Gentoo's Manifest
-- (sha512). Upstream publishes no tarball since 24; the tag is signed
-- (Arch Linux builds it from git, signed by Martin Pitt), the archive is
-- not.
local sha512 =
	"c9e7f868215da67e89d237ad2d288d5e44183fc340a311e484c80607f23d79788d8893401e5f9dfc2475d97eeea0e2af6185686712cdbb42185391f26737e49a"

-- Data files describing the capabilities of media players (mostly USB mass
-- storage players and phones: where music goes, which formats they play),
-- as Arch Linux builds them: the .mpi files, the udev rules and hwdb
-- entries generated from them that tag those devices, and the AppStream
-- metadata that lets software centres offer this package for them. Solid
-- (@main/kde/solid) and GVfs read the device data through udev.

metadata({
	name = "media-player-info",
	repo = "main",
	version = version,
	revision = "1",
	description = "Data files describing media player capabilities, for udev",
	website = "https://www.freedesktop.org/wiki/Software/media-player-info/",
	git = "https://gitlab.freedesktop.org/media-player-info/media-player-info",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martin Pitt and the media-player-info contributors",
		website = "https://www.freedesktop.org/wiki/Software/media-player-info/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/lib/udev/hwdb.d/20-usb-media-players.hwdb" },
		hints = { dnf = "media-player-info", pacman = "media-player-info", apt = "media-player-info" },
	},
	tags = { "data", "udev", "hardware", "audio", "desktop" },
	sources = {
		{
			-- GitLab there may send the archive with another compression, which
			-- fails the hash; Gentoo keeps the original.
			url = {
				"https://gitlab.freedesktop.org/media-player-info/media-player-info/-/archive/"
					.. version
					.. "/media-player-info-v"
					.. version
					.. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/f2/media-player-info-v" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
			-- GitLab names the top directory after the tag and commit
			extract = "mpi",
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
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- udev.pc
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/systemd",
		},
	},
	test = {
		required = {
			-- upstream's check validates the AppStream metadata
			"zoi:@main/appstream",
		},
	},
})

local src = "media-player-info-" .. version

function prepare()
	once.run("prepared", function()
		-- As Gentoo: the archive's directory (media-player-info-26-<commit>)
		-- gets a fixed name.
		sh.run(
			[[
			mv mpi/media-player-info-"$VER"-*/ "$SRC"
			rmdir mpi
			cd "$SRC" && autoreconf -fiv
		]],
			{ SRC = src, VER = version }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--sysconfdir=/etc", "--localstatedir=/var" })
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's check (appstreamcli validate), then the generated data:
	-- hwdb entries and udev rules for the players.
	autotools.check(src)
	sh.run([[
		test -s "$ROOT/usr/share/media-player-info/apple_ipod.mpi"
		grep -q 'ID_MEDIA_PLAYER=' "$ROOT/usr/lib/udev/hwdb.d/20-usb-media-players.hwdb"
		test -s "$ROOT/usr/lib/udev/rules.d/40-usb-media-players.rules"
		test -s "$ROOT/usr/share/metainfo/org.freedesktop.media_player_info.metainfo.xml"
	]])
	return true
end
