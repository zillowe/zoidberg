local version = ZOI.VERSION or "0.8.0"
local sha512 = "3167a53176180b914be2105f64cf097966e2da67c2c2394ceb4b56bf01bcbc7dcda9b2c9bc471ae82d55ba482dc8996e8063f332b4f088e347c17666a4b9adcb"
-- Upstream's own release tarball, pinned by the sha512 Fedora's `sources`
-- publishes for it. Its signature is not checked: upstream has lost access
-- to its signing key (https://github.com/AGWA/git-crypt/issues/245), so
-- Arch Linux does not check it either.

-- git-crypt, built as Arch Linux builds it: linked to the system OpenSSL,
-- with its man page (from DocBook, with the system stylesheets). Upstream
-- has no test suite; test() encrypts a file in a repository and checks
-- that only the checkout sees it in clear.

metadata({
	name = "git-crypt",
	repo = "main/git",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Transparent file encryption in git",
	website = "https://www.agwa.name/projects/git-crypt/",
	git = "https://github.com/AGWA/git-crypt",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andrew Ayer and the git-crypt contributors",
		website = "https://www.agwa.name/projects/git-crypt/",
	},
	bins = { "git-crypt" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "git-crypt" },
		hints = { dnf = "git-crypt", pacman = "git-crypt", apt = "git-crypt" },
	},
	tags = { "cpp", "cli", "git", "encryption", "security" },
	sources = {
		{
			url = "https://www.agwa.name/projects/git-crypt/downloads/git-crypt-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/openssl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/git",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
		},
		optional = {
			"zoi:@core/gnupg: sharing a repository's key with GPG users (add-gpg-user)",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/git",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version },
}

function build()
	-- The man page with the system's DocBook manpage stylesheet, as Arch
	-- Linux (the first installed one). The Makefile takes CXXFLAGS and
	-- LDFLAGS from the environment.
	cmd(
		[[
		xsl=$(ls -d /usr/share/xml/docbook/xsl-stylesheets-*/manpages/docbook.xsl | head -n1)
		test -n "$xsl"
		cd "git-crypt-$VER"
		make ENABLE_MAN=yes PREFIX=/usr DOCBOOK_XSL="$xsl"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "git-crypt-$VER"
		make ENABLE_MAN=yes PREFIX=/usr DESTDIR="$ROOT" install
		install -Dm644 README.md "$ROOT/usr/share/doc/git-crypt/README.md"
		install -Dm644 NEWS.md "$ROOT/usr/share/doc/git-crypt/NEWS.md"
	]],
		opts
	)
	zlicense("git-crypt-" .. version .. "/COPYING")
end

function test()
	-- A symmetric key encrypts a file chosen by .gitattributes: the blob in
	-- git's object store is ciphertext, the checkout is the clear text, and
	-- a fresh clone unlocked with the exported key reads it back.
	cmd(
		[=[
		export HOME="$(mktemp -d "$PWD/git-crypt-home.XXXXXX")"
		export PATH="$ROOT/usr/bin:$PATH"
		export GIT_AUTHOR_NAME=zoi GIT_AUTHOR_EMAIL=zoi@example.invalid
		export GIT_COMMITTER_NAME=zoi GIT_COMMITTER_EMAIL=zoi@example.invalid
		git-crypt --version 2>&1 | grep -qF "$VER"
		test -s "$ROOT/usr/share/man/man1/git-crypt.1"
		cd "$HOME"
		git init -q repo
		cd repo
		git-crypt init
		printf 'secret.txt filter=git-crypt diff=git-crypt\n' > .gitattributes
		printf 'zoidberg\n' > secret.txt
		git add .gitattributes secret.txt
		git commit -qm secret
		git cat-file -p HEAD:secret.txt | head -c 10 | grep -q GITCRYPT
		test "$(cat secret.txt)" = zoidberg
		git-crypt export-key "$HOME/key"
		cd "$HOME"
		git clone -q repo clone
		cd clone
		if grep -q zoidberg secret.txt; then
			echo "the locked clone shows the clear text" >&2
			exit 1
		fi
		git-crypt unlock "$HOME/key"
		test "$(cat secret.txt)" = zoidberg
		cd /
		rm -rf "$HOME"
	]=],
		opts
	)
	return true
end
