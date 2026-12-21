local version = ZOI.VERSION or "2.26"
local sha512 = "067dfea41a327cacd376771168bedc3c3db6dd2f72cc7875119a2941567464f21c7f1725d15c4d734118770e3e664c3da029f71782e2d243504ec17e3fa0c144"
-- Release signing key (Carlo Wood), listed in the GNU keyring.
local signing_key = "8020B2666305EE2FD53E6827C155A4EEE4E527A2"

metadata({
	name = "which",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A utility to show the full path of commands",
	website = "https://savannah.gnu.org/projects/which/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "which" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "which" },
		hints = { dnf = "which", pacman = "which" },
	},
	tags = { "c", "cli" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/which/which-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/which/which-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/which/which-" .. version .. ".tar.gz",
			},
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "which-$VER"
		./configure --prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[make -C "which-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("which-" .. version .. "/COPYING")
end

function test()
	-- The staged which finds programs on a PATH of its own, all of them
	-- with -a, and fails for a missing one.
	cmd(
		[[
		W="$ROOT/usr/bin/which"
		"$W" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/which-test.XXXXXX")"
		mkdir "$w/a" "$w/b"
		printf '#!/bin/sh\n' > "$w/a/zoitool"
		cp "$w/a/zoitool" "$w/b/zoitool"
		chmod +x "$w/a/zoitool" "$w/b/zoitool"
		test "$(PATH="$w/a:$w/b" "$W" zoitool)" = "$w/a/zoitool"
		test "$(PATH="$w/a:$w/b" "$W" -a zoitool | wc -l)" = 2
		if PATH="$w/a" "$W" zoi-missing 2>/dev/null; then
			echo "which found a missing program" >&2
			exit 1
		fi
		rm -rf "$w"
	]],
		opts
	)
	return true
end
