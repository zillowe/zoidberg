local version = ZOI.VERSION or "0.90"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball or signature, so GitHub's archive
-- of the release tag is used. This hash matches Arch Linux's sha512sums for
-- the same archive.
local sha512 =
	"0731835a04063c5eac8ed0ed37cd92cc5d2dd1c58cbd94e158b7dfbb7bc0e2f84a6484fffd9009bf2920652a36fb737044b2e1fb67fb1679ee7150855bc9a15e"

-- As Arch Linux builds it, with the systemd unit and the man page
-- (generated with ronn).
-- Upstream has no test suite. Rocky Linux does not ship espeakup.

metadata({
	name = "espeakup",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "A light weight connector for espeak-ng and speakup",
	website = "https://github.com/linux-speakup/espeakup",
	git = "https://github.com/linux-speakup/espeakup",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "William Hubbs, Chris Brannon and the Speakup developers",
		website = "https://github.com/linux-speakup/espeakup",
	},
	bins = { "espeakup" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "espeakup" },
		hints = { dnf = "espeakup", pacman = "espeakup" },
	},
	tags = { "c", "daemon", "accessibility", "speech", "console", "screen-reader" },
	sources = {
		{
			url = "https://github.com/linux-speakup/espeakup/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "espeakup-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/espeak-ng",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- the man page
					"zoi:@core/ruby/ronn-ng",
					-- systemd.pc (in the main package, not :libs), for the unit
					-- directory.
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/alsa/lib",
			"zoi:@core/espeak-ng",
			"zoi:@core/glibc",
			-- modprobe, which espeakup.service runs to load speakup_soft.
			"zoi:@core/kmod",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local src = "espeakup-" .. version

function build()
	meson.setup(src, "build", { "-Dsystemd=enabled", "-Dman=enabled" })
	meson.compile("build")
end

function package()
	-- espeakup.service loads the speakup_soft kernel module and is wanted
	-- by sound.target, so once enabled it starts with the first sound card.
	meson.install("build")
	zdoc(src .. "/README.md")
	zlicense(src .. "/COPYING")
end

function test()
	-- espeakup itself needs /dev/softsynth (speakup): its version and
	-- options, and its unit.
	sh.run(
		[[
		"$ROOT/usr/bin/espeakup" --version | grep -F "$VER"
		"$ROOT/usr/bin/espeakup" --help 2>&1 | grep -q -- '--default-voice'
		test -s "$ROOT/usr/share/man/man8/espeakup.8"
		grep -q '^ExecStart=/usr/bin/espeakup ' "$ROOT/usr/lib/systemd/system/espeakup.service"
	]],
		{ VER = version }
	)
	return true
end
