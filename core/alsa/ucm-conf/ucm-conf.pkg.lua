local version = ZOI.VERSION or "1.2.16.1"
-- Matches Arch Linux's sha512sums for the same tarball.
local sha512 =
	"df25a29afc3b87347fa89f3fe60ebda68068acdaf68e081b58455ebee319c21e82af4076ba1f10781ba620a9e8efa6e65db27c5989d63a429d44a715dbd1d460"
-- ALSA Release Team (Package Signing Key v1), published by upstream as
-- https://www.alsa-project.org/files/pub/gpg-release-key-v1.txt and listed
-- by Arch Linux.
local signing_key = "F04DF50737AC1A884C4B3D718380596DA6E59C91"

metadata({
	name = "ucm-conf",
	repo = "core/alsa",
	version = version,
	revision = "2",
	description = "ALSA Use Case Manager configuration (and topologies)",
	website = "https://www.alsa-project.org/",
	git = "https://github.com/alsa-project/alsa-ucm-conf",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jaroslav Kysela, Takashi Iwai and the ALSA project",
		website = "https://www.alsa-project.org/",
	},
	-- @core/alsa-ucm-conf before it moved here.
	replaces = { "@core/alsa-ucm-conf<=1.2.16.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/share/alsa/ucm2" },
		hints = { dnf = "alsa-ucm", pacman = "alsa-ucm-conf" },
	},
	tags = { "data", "audio", "alsa" },
	sources = {
		{
			url = "https://www.alsa-project.org/files/pub/lib/alsa-ucm-conf-" .. version .. ".tar.bz2",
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
					"zoi:@core/coreutils",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function package()
	-- As Arch Linux: only ucm2/ (the ucm/ directory of the old format
	-- holds just a README now).
	cmd(
		[[
		cd "alsa-ucm-conf-$VER"
		install -vdm755 "$ROOT/usr/share/alsa"
		cp -a ucm2 "$ROOT/usr/share/alsa/"
		install -vDm644 ucm2/README.md -t "$ROOT/usr/share/doc/alsa-ucm-conf/ucm2"
	]],
		opts
	)

	local src = "alsa-ucm-conf-" .. version
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	cmd([[test -f "$ROOT/usr/share/alsa/ucm2/ucm.conf"]], opts)
	return true
end
