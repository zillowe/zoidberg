local version = ZOI.VERSION or "2.47.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
local sha512 = "8c3c329389a4657b14320733323bf0048e44f09280aca381195c706aedf084ab2c125a6cd3f5290d2173df28519cec551b41558db9a0a0578d2d0a316d000a69"
-- Upstream's release tarball (unsigned), pinned by the sha512 Alpine
-- Linux's APKBUILD and Fedora's `sources` publish; its sha256 matches Arch
-- Linux's PKGBUILD.

-- git-filter-repo, built as Arch Linux builds it: the Python module and
-- the git-filter-repo command from a wheel, upstream's man page, and the
-- fix for Python 3.14 Arch carries (patches/0001, upstream commit
-- c1d8461e). Upstream's test suite runs in test(), as Arch's check().

metadata({
	name = "git-filter-repo",
	repo = "main/git",
	version = version,
	revision = "1",
	description = "Quickly rewrite git repository history (filter-branch replacement)",
	website = "https://github.com/newren/git-filter-repo",
	git = "https://github.com/newren/git-filter-repo",
	license = "MIT OR GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Elijah Newren and the git-filter-repo contributors",
		website = "https://github.com/newren/git-filter-repo",
	},
	bins = { "git-filter-repo" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "git-filter-repo" },
		hints = { dnf = "git-filter-repo", pacman = "git-filter-repo", apt = "git-filter-repo" },
	},
	tags = { "python", "cli", "git", "history" },
	sources = {
		{
			url = "https://github.com/newren/git-filter-repo/releases/download/v"
				.. version
				.. "/git-filter-repo-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/setuptools-scm",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/git",
			"zoi:@core/rsync",
		},
	},
	runtime = {
		required = {
			"zoi:@core/git",
			"zoi:@core/python",
		},
	},
})

local src = "git-filter-repo-" .. version

function prepare()
	sh.run(
		[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-fix-replace-text-for-python-3.14.patch"]],
		{ SRC = src }
	)
end

function build()
	-- The tarball is no git checkout, so setuptools-scm is told the version.
	sh.run(
		[[
		export SETUPTOOLS_SCM_PRETEND_VERSION="$VER"
		cd "$SRC"
		python -m build --wheel --no-isolation
	]],
		{ SRC = src, VER = version }
	)
end

function package()
	python.install(src)
	zman(src .. "/Documentation/man1/git-filter-repo.1")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.gpl")
	zlicense(src .. "/COPYING.mit")
end

function test()
	-- Upstream's test suite (Arch Linux's check()), then the staged command:
	-- it removes a file from the whole history of a fresh repository.
	sh.run(
		[=[
		export HOME="$(mktemp -d "$PWD/gfr-home.XXXXXX")"
		export GIT_AUTHOR_NAME=zoi GIT_AUTHOR_EMAIL=zoi@example.invalid
		export GIT_COMMITTER_NAME=zoi GIT_COMMITTER_EMAIL=zoi@example.invalid
		# t9390.46 takes write permission off a directory, which does not
		# stop root (builds run as root).
		(cd "$SRC" && GIT_SKIP_TESTS=t9390.46 ./t/run_tests)

		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		export PYTHONPATH="$site" PATH="$ROOT/usr/bin:$PATH"
		git filter-repo --version | grep -q .
		PYTHONPATH="$site" python3 -P -c 'import git_filter_repo'
		cd "$HOME"
		git init -q repo
		cd repo
		printf 'keep\n' > keep.txt
		printf 'drop\n' > secret.txt
		git add keep.txt secret.txt
		git commit -qm one
		git filter-repo --force --invert-paths --path secret.txt
		test "$(git log --all --format=%H -- secret.txt | wc -l)" -eq 0
		test -f keep.txt
		test ! -e secret.txt
		cd /
		rm -rf "$HOME"
	]=],
		{ SRC = src }
	)
	return true
end
