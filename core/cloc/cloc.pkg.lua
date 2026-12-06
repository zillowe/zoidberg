local version = ZOI.VERSION or "2.12"
local sha512 = "08a4f8f16a91abf4a9f86736098308534f24dffe29777b1126e81ec4b3ef7477253464f1627000a46bd8aad981a82bbfbc501531932998e2b8dd246dea183237"
-- Upstream publishes no signature, and its release assets are only the
-- single-file cloc-2.12.pl (with Regexp::Common and Algorithm::Diff copied
-- in) and a Windows build, no source tarball. This is GitHub's archive of
-- the v2.12 tag, pinned by hash; it holds the Unix/ installation that uses
-- the system Perl modules (Arch Linux builds the same tag).

metadata({
	name = "cloc",
	repo = "core",
	version = version,
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/perl/algorithm-diff",
					"zoi:@core/perl/regexp-common",
				},
			},
		},
	},
	-- Arch Linux also depends on Parallel::ForkManager, which only
	-- `--processes` uses; it is not packaged yet, and with
	-- patches/0001 cloc runs without it.
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/algorithm-diff",
			"zoi:@core/perl/regexp-common",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/AlDanial/cloc/archive/refs/tags/v$VER.tar.gz" \
			-o "cloc-$VER.tar.gz"
		echo "$SHA512  cloc-$VER.tar.gz" | sha512sum -c -
		tar -xf "cloc-$VER.tar.gz"
		cd "cloc-$VER"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
	]],
		opts
	)
end

function build()
	-- Only the manual page is built (from cloc.1.pod); the syntax check
	-- runs against the system modules. podchecker and pod2man are in
	-- Perl's script directory, which only login shells have on PATH
	-- (/etc/profile.d/perlbin.sh).
	cmd(
		[[
		export PATH="$PATH:/usr/bin/core_perl"
		cd "cloc-$VER/Unix"
		make man
		perl -cw cloc
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "cloc-$VER/Unix"
		install -Dm755 cloc "$ROOT/usr/bin/cloc"
	]],
		opts
	)

	local src = "cloc-" .. version
	zman(src .. "/Unix/cloc.1")
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- Counts a small file with the staged script, so the modules it needs
	-- must load.
	cmd(
		[[
		printf 'int main(void)\n{\n\t/* comment */\n\treturn 0;\n}\n' > cloc-test.c
		"$ROOT/usr/bin/cloc" --quiet --csv cloc-test.c | grep -q '^1,C,0,1,4'
	]],
		opts
	)
	return true
end
