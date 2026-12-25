local version = ZOI.VERSION or "2.12"
local sh = REQUIRE("sh")
local sha512 =
	"08a4f8f16a91abf4a9f86736098308534f24dffe29777b1126e81ec4b3ef7477253464f1627000a46bd8aad981a82bbfbc501531932998e2b8dd246dea183237"
-- Upstream publishes no signature, and its release assets are only the
-- single-file cloc-2.12.pl (with Regexp::Common and Algorithm::Diff copied
-- in) and a Windows build, no source tarball. This is GitHub's archive of
-- the v2.12 tag, pinned by hash; it holds the Unix/ installation that uses
-- the system Perl modules (Arch Linux builds the same tag).

-- As Arch Linux builds it: Unix/cloc, which uses the system's
-- Regexp::Common, Algorithm::Diff and Parallel::ForkManager (for
-- --processes), its manual, and the checks and
-- tests Arch runs. Rocky Linux does not ship cloc.

metadata({
	name = "cloc",
	repo = "core",
	version = version,
	revision = "3",
	description = "Count lines of code: blank lines, comment lines and physical lines of source code in many languages",
	website = "https://github.com/AlDanial/cloc",
	git = "https://github.com/AlDanial/cloc",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Al Danial",
		website = "https://github.com/AlDanial/cloc",
	},
	bins = { "cloc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cloc" },
		hints = { dnf = "cloc", pacman = "cloc" },
	},
	tags = { "perl", "cli", "code", "statistics" },
	sources = {
		{
			url = "https://github.com/AlDanial/cloc/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "cloc-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the --vcs git tests
					"zoi:@core/git",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/algorithm-diff",
					"zoi:@core/perl/parallel-forkmanager",
					"zoi:@core/perl/regexp-common",
					-- the tests' Python wheel
					"zoi:@core/unzip",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/algorithm-diff",
			"zoi:@core/perl/parallel-forkmanager",
			"zoi:@core/perl/regexp-common",
		},
	},
})

local src = "cloc-" .. version

function build()
	-- Only the manual page is built (from cloc.1.pod). podchecker and
	-- pod2man are in Perl's script directory, which only login shells
	-- have on PATH (/etc/profile.d/perlbin.sh).
	sh.run([[export PATH="$PATH:/usr/bin/core_perl" && make -C "$SRC/Unix" man]], { SRC = src })
end

function package()
	sh.run([[install -Dm755 "$SRC/Unix/cloc" "$ROOT/usr/bin/cloc"]], { SRC = src })
	zman(src .. "/Unix/cloc.1")
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's checks and tests as Arch Linux runs them (the script's
	-- and manual's syntax, the per-language counts and the options), on
	-- Unix/cloc, the script shipped (-u; Arch tests the all-in-one one).
	-- t/02_git.t clones a repository and is left out, as by Arch. The
	-- --vcs git tests list files with git, so the source tree is made a
	-- repository first, as Arch's git checkout is. Then the staged script
	-- counts a small file.
	sh.run(
		[[
		export PATH="$PATH:/usr/bin/core_perl"
		cd "$SRC"
		if [ ! -d .git ]; then
			git init -q
			git add -A
			git -c user.name=zoi -c user.email=zoi@localhost commit -q -m "cloc $VER"
		fi
		cd Unix
		make test-perl test-pod
		perl t/00_C.t -u
		perl t/01_opts.t -u
	]],
		{ SRC = src, VER = version }
	)
	sh.run([[
		printf 'int main(void)\n{\n\t/* comment */\n\treturn 0;\n}\n' > cloc-test.c
		"$ROOT/usr/bin/cloc" --quiet --csv cloc-test.c | grep -q '^1,C,0,1,4'
		# --processes loads Parallel::ForkManager.
		"$ROOT/usr/bin/cloc" --quiet --csv --processes=2 cloc-test.c | grep -q '^1,C,0,1,4'
	]])
	return true
end
