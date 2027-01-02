local version = ZOI.VERSION or "20261222"
local sha512 = "d93e0aa17fda4c5e449873ed2c40e6f97e3f576cbe786ffbf6f4b09bd7baedc0bc1697f7aea5119fa677e886fd6ada572d7c7ba68b4df53010ae7603b49138ed"
-- The hash matches Alpine Linux's APKBUILD (sha512).

-- Upstream signs releases (Ole Tange, GNU parallel's author, key
-- CDA01A4208C4F74506107E7BD1AB451688888888; listed as a valid key by Arch
-- Linux), but the key is bound only with SHA-1 self-signatures, which Zoi's
-- verifier (Sequoia's standard policy) rejects. The pinned hash, checked as
-- above, is the trust anchor; the signature verified with GnuPG when
-- this release was packaged.

metadata({
	name = "parallel",
	repo = "core",
	version = version,
	revision = "1",
	description = "A shell tool for executing jobs in parallel",
	website = "https://www.gnu.org/software/parallel/",
	license = "GPL-3.0-or-later AND GFDL-1.3-or-later AND CC-BY-SA-4.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ole Tange",
		website = "https://www.gnu.org/software/parallel/",
	},
	bins = { "env_parallel", "niceload", "parallel", "parcat", "parset", "parsort", "sem", "sql" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "parallel" },
		hints = { dnf = "parallel", pacman = "parallel" },
	},
	tags = { "perl", "cli", "parallel" },
	sources = {
		{
			url = "https://ftpmirror.gnu.org/gnu/parallel/parallel-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/procps-ng",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TOP = "parallel-" .. version } }

function prepare()
	cmd(
		[[
		# Arch Linux's patches, from patches/.
		patch -d "$TOP" -Np1 -i "$PKGLUADIR/patches/0001-remove-citation-things.patch"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("parallel-" .. version .. "/LICENSES/GPL-3.0-or-later.txt")
	zlicense("parallel-" .. version .. "/LICENSES/GFDL-1.3-or-later.txt")
	zlicense("parallel-" .. version .. "/LICENSES/CC-BY-SA-4.0.txt")
end

function test()
	-- The staged parallel runs jobs in parallel and keeps their output in
	-- input order (-k), substitutes arguments, and reports a failing job's
	-- exit status.
	cmd(
		[[
		P="$ROOT/usr/bin/parallel"
		"$P" --version | grep -qF "$VER"
		export HOME="$(mktemp -d "$PWD/parallel-home.XXXXXX")"
		test "$("$P" -j3 -k 'sleep 0.{}; echo {}' ::: 3 1 2 | tr '\n' ' ')" = "3 1 2 "
		test "$("$P" -k echo {.}-{/} ::: dir/a.txt dir/b.txt | tr '\n' ' ')" = "dir/a-a.txt dir/b-b.txt "
		set +e
		"$P" 'exit {}' ::: 0 3 >/dev/null 2>&1
		rc=$?
		set -e
		test "$rc" = 1
		rm -rf "$HOME"
	]],
		opts
	)
	return true
end
