local version = ZOI.VERSION or "2.19.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- The release is not signed. The hash matches Gentoo's Manifest, Alpine
-- Linux's APKBUILD and Arch Linux's b2sums.
local sha512 =
	"d9150bf6755ec4b62e7ec50cdf19ab5ecca3d242a7374909a024dec364b4d2986b3855b9f40f431bbbbd84eaddf979d4ffe7a1cacf7e654801ea6043d7503ddd"

-- As Arch Linux builds it: loaded by /etc/bash.bashrc (bash's files/), not
-- from /etc/profile.d, so other shells reading profile.d do not load it.
-- Rocky Linux's removals of completions other packages ship are not needed
-- since 2.18: bash-completion's own are in completions-core and
-- completions-fallback, which a package's own completions/ file overrides.

metadata({
	name = "bash-completion",
	repo = "core",
	version = version,
	revision = "3",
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
	sources = {
		{
			url = "https://github.com/scop/bash-completion/releases/download/" .. version .. "/bash-completion-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the checks, and test()
					"zoi:@core/bash",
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
	-- The pytest suite's harness (test/requirements.txt, without the
	-- optional pytest-xdist).
	test = {
		required = {
			"zoi:@core/python/pexpect",
			"zoi:@core/python/pytest",
		},
	},
})

local src = "bash-completion-" .. version

function build()
	-- Serially, as Arch Linux (options=(!makeflags)): the completion
	-- symlinks are made in the same directories in parallel steps.
	autotools.configure(src, { "--sysconfdir=/etc" })
	autotools.make(src, { "-j1" })
end

function package()
	autotools.install(src)
	sh.run([[rm "$ROOT/etc/profile.d/bash_completion.sh"; rmdir "$ROOT/etc/profile.d"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's checks that need no test harness: bash parses every
	-- completion file (as Rocky Linux runs them). Then, beyond Arch Linux
	-- (which runs no tests), the framework's unit tests from upstream's
	-- pytest suite (test/t/unit, driving bash through pexpect); the rest of
	-- the suite completes hundreds of programs and is meant for upstream's
	-- CI containers. Then the staged framework loads tar's completion on
	-- demand and completes an option with it.
	autotools.check(src)
	sh.run(
		[[
		export HOME="$PWD/bc-home"
		mkdir -p "$HOME"
		cd "$SRC/test"
		python3 -m pytest -p no:cacheprovider t/unit
	]],
		{ SRC = src }
	)
	sh.run([[
		export HOME="$PWD/bc-home"
		mkdir -p "$HOME"
		bash --norc --noprofile -c '
			. "$1/usr/share/bash-completion/bash_completion"
			_comp_load tar
			spec=$(complete -p tar)
			fn=${spec#*-F }
			fn=${fn%% *}
			COMP_WORDS=(tar --creat)
			COMP_CWORD=1
			COMP_LINE="tar --creat"
			COMP_POINT=${#COMP_LINE}
			"$fn" tar --creat tar
			test "${COMPREPLY[*]}" = --create
		' _ "$ROOT"
		test -f "$ROOT/usr/share/pkgconfig/bash-completion.pc"
	]])
	return true
end
