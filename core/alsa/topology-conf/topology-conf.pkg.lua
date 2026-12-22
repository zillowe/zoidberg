local version = ZOI.VERSION or "1.2.5.1"
-- Matches Arch Linux's sha512sums for the same tarball.
local sha512 =
	"b34176b213e1afcb61fee19b569d6422a7692b62cf08b0ef651f2fbb1eefe49f25ca6386d0bfcec7152d4b5ed3daa84edb900181d40169e777751ae033125374"
-- ALSA Release Team (Package Signing Key v1), published by upstream as
-- https://www.alsa-project.org/files/pub/gpg-release-key-v1.txt and listed
-- by Arch Linux.
local signing_key = "F04DF50737AC1A884C4B3D718380596DA6E59C91"

metadata({
	name = "topology-conf",
	repo = "core/alsa",
	version = version,
	revision = "2",
	description = "ALSA topology configuration files",
	website = "https://www.alsa-project.org/",
	git = "https://github.com/alsa-project/alsa-topology-conf",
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
	-- @core/alsa-topology-conf before it moved here.
	replaces = { "@core/alsa-topology-conf<=1.2.5.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/share/alsa/topology" },
		hints = { dnf = "alsa-lib", pacman = "alsa-topology-conf" },
	},
	tags = { "data", "audio", "alsa" },
	sources = {
		{
			url = "https://www.alsa-project.org/files/pub/lib/alsa-topology-conf-" .. version .. ".tar.bz2",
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
	-- As Arch Linux: the configuration files only, one directory per
	-- topology.
	cmd(
		[[
		cd "alsa-topology-conf-$VER"
		for dir in topology/*; do
			install -vDm644 "$dir"/*.conf \
				-t "$ROOT/usr/share/alsa/topology/$(basename "$dir")"
		done
	]],
		opts
	)

	local src = "alsa-topology-conf-" .. version
	zdoc(src .. "/README.md")
	zlicense(src .. "/LICENSE")
end

function test()
	cmd([[test -f "$ROOT/usr/share/alsa/topology/broadwell/broadwell.conf"]], opts)
	return true
end
