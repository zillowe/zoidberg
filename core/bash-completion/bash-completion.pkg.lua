local version = ZOI.VERSION or "2.19.0"
-- The release is not signed. The hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 = "d9150bf6755ec4b62e7ec50cdf19ab5ecca3d242a7374909a024dec364b4d2986b3855b9f40f431bbbbd84eaddf979d4ffe7a1cacf7e654801ea6043d7503ddd"

metadata({
	name = "bash-completion",
	repo = "core",
	version = version,
	revision = "1",
	description = "Programmable completion functions for bash",
	website = "https://github.com/scop/bash-completion",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The bash-completion authors",
		website = "https://github.com/scop/bash-completion",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "shell", "bash", "completion" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://github.com/scop/bash-completion/releases/download/$VER"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "${2:-$1}" && return 0
			done
			return 1
		}
		fetch "bash-completion-$VER.tar.xz" "bash-completion-$VER.tar.xz"
		echo "$SHA512  bash-completion-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	cmd([[tar -xf "bash-completion-$VER.tar.xz"]], opts)
end

function build()
	cmd(
		[[
		cd "bash-completion-$VER"
		./configure --prefix=/usr --sysconfdir=/etc
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "bash-completion-$VER"
		make DESTDIR="$ROOT" install
		# Loaded by bash itself (/etc/bash.bashrc), as Arch Linux does.
		rm "$ROOT/etc/profile.d/bash_completion.sh"
	]],
		opts
	)
	zlicense("bash-completion-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/share/bash-completion/bash_completion"
	]],
		opts
	)
	return true
end
