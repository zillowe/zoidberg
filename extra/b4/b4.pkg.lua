local version = ZOI.VERSION or "0.16.0"
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- kernel.org's release tarball, checked against its signature (of the
-- uncompressed tar).
local sha512 =
	"39789ddc27c94be5506a16619c19a0745de47764b8be0be328f2016962cd6df9b8b7223b32df2c7e8dcf0a457c609b6051ae1c8e07259a496267ff567f32299a"
-- Konstantin Ryabitsev, whom Arch Linux lists too.
-- The key file joins two states of it in kernel.org's pgpkeys repository: its
-- owner made its own signatures anew on 2026-04-30 (no SHA-1), and with only
-- those the key is not valid for what was signed before.
local signing_key = "DE0E66E32F1FDD0902666B96E63EDCA9329DD07E"

-- b4, which fetches, checks, applies and sends patch series through public-inbox
-- archives such as lore.kernel.org, as Arch Linux builds it. Without Textual,
-- which is not packaged, the full-screen `b4 review tui` and `b4 bugs tui` are
-- not available.

metadata({
	name = "b4",
	repo = "extra",
	version = version,
	revision = "1",
	description = "Work with patch series in public-inbox archives such as lore.kernel.org",
	website = "https://b4.docs.kernel.org/",
	git = "https://git.kernel.org/pub/scm/utils/b4/b4.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Konstantin Ryabitsev",
		website = "https://b4.docs.kernel.org/",
	},
	bins = { "b4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "b4" },
		hints = { dnf = "b4", pacman = "b4", apt = "b4" },
	},
	tags = { "python", "git", "email", "patches", "kernel", "cli" },
	sources = {
		{
			url = "https://cdn.kernel.org/pub/software/devel/b4/b4-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = { "https://cdn.kernel.org/pub/software/devel/b4/b4-" .. version .. ".tar.sign" },
			sig_decompressed = true,
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/requests",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/shtab",
					"zoi:@core/python/wheel",
					"zoi:@core/which",
					-- b4 is imported for its shell completions
					"zoi:@extra/patatt",
					"zoi:@main/python/dkimpy",
					"zoi:@main/python/ezgb",
					"zoi:@main/python/liblore",
					"zoi:@main/python/pygit2",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/git",
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-asyncio",
			"zoi:@extra/patatt",
			"zoi:@main/python/dkimpy",
			"zoi:@main/python/ezgb",
			"zoi:@main/python/liblore",
			"zoi:@main/python/pygit2",
			"zoi:@main/python/pynacl",
		},
	},
	runtime = {
		required = {
			"zoi:@core/git",
			"zoi:@core/python",
			"zoi:@core/python/requests",
			"zoi:@extra/patatt",
			"zoi:@main/python/dkimpy",
			"zoi:@main/python/dnspython",
			"zoi:@main/python/ezgb",
			"zoi:@main/python/liblore",
			"zoi:@main/python/pygit2",
		},
	},
})

local src = "b4-" .. version

function build()
	python.build(src)
	sh.run(
		[[
		cd "$SRC"
		misc/tc-generate.sh bash > b4.bash
		misc/tc-generate.sh zsh > _b4
		grep -q shtab b4.bash
		grep -q shtab _b4
	]],
		{ SRC = src }
	)
end

function package()
	python.install(src)
	sh.run(
		[=[
		install -Dm644 "$SRC/src/b4/man/b4.1" -t "$ROOT/usr/share/man/man1"
		install -Dm644 "$SRC/b4.bash" "$ROOT/usr/share/bash-completion/completions/b4"
		install -Dm644 "$SRC/_b4" -t "$ROOT/usr/share/zsh/site-functions"
	]=],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, on the staged package: without the trailer tests
	-- Arch Linux leaves out too, and those that need Textual.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		w="$(mktemp -d "$PWD/b4-test.XXXXXX")"
		(
			cd "$SRC"
			rm -rf src/b4
			HOME="$w" PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider \
				-k 'not test_trailers and not TestSuspendToShellCwd' \
				--ignore-glob='*test_tui_*' \
				--ignore=src/tests/test_display_width.py \
				--ignore=src/tests/test_review.py \
				--ignore=src/tests/test_review_tracking.py \
				src/tests
		)
		test "$(HOME="$w" PYTHONPATH="$site" python3 -P "$ROOT/usr/bin/b4" --version)" = "$VER"
		rm -rf "$w"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
