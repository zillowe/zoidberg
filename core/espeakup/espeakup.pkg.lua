local version = ZOI.VERSION or "0.90"
-- Upstream publishes no release tarball or signature, so GitHub's archive
-- of the release tag is used. This hash matches Arch Linux's sha512sums for
-- the same archive.
local sha512 =
	"0731835a04063c5eac8ed0ed37cd92cc5d2dd1c58cbd94e158b7dfbb7bc0e2f84a6484fffd9009bf2920652a36fb737044b2e1fb67fb1679ee7150855bc9a15e"

metadata({
	name = "espeakup",
	repo = "core",
	version = version,
	revision = "1",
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
					"zoi:@core/alsa-lib",
					"zoi:@core/espeak-ng",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- systemd.pc (in the main package, not :libs), for the unit
					-- directory.
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/alsa-lib",
			"zoi:@core/espeak-ng",
			"zoi:@core/glibc",
			-- modprobe, which espeakup.service runs to load speakup_soft.
			"zoi:@core/kmod",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- As Arch Linux (arch-meson), with the systemd unit, but without the
	-- man page: it is generated with ronn (ruby-ronn-ng), which Zoidberg
	-- does not package.
	cmd(
		[[
		meson setup "espeakup-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--wrap-mode=nodownload \
			-Db_pie=true \
			-Dsystemd=enabled \
			-Dman=disabled
		meson compile -C build -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- espeakup.service loads the speakup_soft kernel module and is wanted
	-- by sound.target, so once enabled it starts with the first sound card.
	cmd([[meson install -C build --destdir "$ROOT"]], opts)

	local src = "espeakup-" .. version
	zdoc(src .. "/README.md")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream has no test suite; espeakup itself needs /dev/softsynth.
	cmd(
		[[
		"$ROOT/usr/bin/espeakup" --version | grep -F "$VER"
		test -f "$ROOT/usr/lib/systemd/system/espeakup.service"
		grep -q '^ExecStart=/usr/bin/espeakup ' \
			"$ROOT/usr/lib/systemd/system/espeakup.service"
	]],
		opts
	)
	return true
end
