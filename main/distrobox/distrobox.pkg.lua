local version = ZOI.VERSION or "2.0.1"
-- Upstream publishes no tarball or signature. This is GitHub's archive of the
-- 1.8.2.6 tag, pinned by hash; it matches Fedora's sources, Alpine Linux's
-- APKBUILD and Gentoo's Manifest (sha512).
local sha512 =
	"8a4bb19a82dbcfccb37f565d6087e4fc8c06ae1d214b6dc2924a9c02de252c12ec55bc29833c8bfe612b103e291e06b7c94f125e41935081012c4074771cf306"

-- Distrobox, containers of any Linux distribution integrated with the host
-- (home, Wayland, audio, devices, exported applications), as Arch Linux
-- installs it: the POSIX shell scripts, manual pages, icons, Bash and Z shell
-- completions and the documentation. It runs on podman (Docker is not
-- packaged).

metadata({
	name = "distrobox",
	repo = "main",
	version = version,
	revision = "1",
	description = "Use any Linux distribution inside your terminal",
	website = "https://distrobox.it/",
	git = "https://github.com/89luca89/distrobox",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Luca Di Maio and the Distrobox contributors",
		website = "https://distrobox.it/",
	},
	bins = {
		"distrobox",
		"distrobox-assemble",
		"distrobox-create",
		"distrobox-enter",
		"distrobox-ephemeral",
		"distrobox-export",
		"distrobox-generate-entry",
		"distrobox-host-exec",
		"distrobox-init",
		"distrobox-list",
		"distrobox-rm",
		"distrobox-stop",
		"distrobox-upgrade",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "distrobox" },
		hints = { dnf = "distrobox", pacman = "distrobox", apt = "distrobox" },
	},
	tags = { "shell", "containers", "cli", "development" },
	sources = {
		{
			url = "https://github.com/89luca89/distrobox/archive/refs/tags/" .. version .. ".tar.gz",
			name = "distrobox-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/util-linux",
			"zoi:@main/podman",
		},
	},
})

local src = "distrobox-" .. version
-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { SRC = src, VER = version } }

function package()
	cmd(
		[[
		cd "$SRC"
		./install -P "$ROOT/usr"
		find docs -name "*.md" -exec install -Dm644 -t "$ROOT/usr/share/doc/distrobox" {} +
	]],
		opts
	)
	zlicense(src .. "/COPYING.md")
end

function test()
	-- No test suite upstream: every staged command reports the version (as
	-- Fedora's check; 1.8.2.6's still say 1.8.2.5), and the shell scripts
	-- parse.
	cmd(
		[[
		b="$ROOT/usr/bin"
		for c in distrobox distrobox-create distrobox-enter distrobox-export distrobox-init distrobox-list distrobox-rm distrobox-stop distrobox-host-exec; do
			"$b/$c" -V 2>&1 | grep -qF "distrobox: ${VER%.*}."
		done
		for c in "$b"/distrobox*; do
			sh -n "$c"
		done
		test -s "$ROOT/usr/share/man/man1/distrobox.1"
		test -f "$ROOT/usr/share/icons/hicolor/scalable/apps/terminal-distrobox-icon.svg"
	]],
		opts
	)
	return true
end
