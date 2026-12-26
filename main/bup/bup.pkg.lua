local version = ZOI.VERSION or "0.34.1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarballs (Arch Linux builds the git tag);
-- this is Debian's orig tarball of the release, fetched from Debian's
-- mirror, pinned by the hash Debian's .dsc lists (SHA256). Upstream signs
-- nothing.
local sha256 = "cfbb75f07448bc7d34f5fa4c1174664236f48f46858997824d1b2aacc012b5c3"

-- bup, a backup system that stores data in git packfiles, as Arch Linux
-- builds it: its C helpers (with ACL and readline support), -Werror
-- dropped (as Arch Linux), installed into /usr. Its runtime dependencies
-- as Arch Linux lists them: par2 (@main/par2cmdline) for recovery blocks,
-- fuse-python (@main/python/fuse-python) for bup fuse and pyxattr
-- (@main/python/pyxattr) for extended attributes; git is added, as Fedora
-- does (bup init runs it). Kup (@main/kde/kup) uses it as a backup
-- backend. bup web's Tornado is optional, as in Arch Linux. The manual
-- pages (and their HTML copies) are rendered with @main/pandoc, which the
-- build finds by itself, as Arch Linux's. Upstream's test suite is not run (Arch Linux runs none; it wants rsync,
-- root for its metadata tests and a long run); test() backs up and
-- restores a directory with the staged program, and browses the backup
-- through bup web.

metadata({
	name = "bup",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Efficient backup system based on the git packfile format",
	website = "https://bup.github.io/",
	git = "https://github.com/bup/bup",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Avery Pennarun, Rob Browning and the bup contributors",
		website = "https://bup.github.io/",
	},
	bins = { "bup" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "bup" },
		hints = { dnf = "bup", pacman = "bup", apt = "bup" },
	},
	tags = { "python", "backup", "git", "deduplication" },
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/b/bup/bup_" .. version .. ".orig.tar.gz",
			name = "bup-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl:dev",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/readline",
					-- The manual pages.
					"zoi:@main/pandoc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl",
			"zoi:@core/bash",
			"zoi:@core/git",
			"zoi:@core/glibc",
			"zoi:@core/python",
			"zoi:@core/readline",
			"zoi:@main/par2cmdline",
			"zoi:@main/python/fuse-python",
			"zoi:@main/python/pyxattr",
		},
		optional = {
			"zoi:@main/python/tornado: bup web",
		},
	},
	test = {
		required = {
			"zoi:@main/python/fuse-python",
			"zoi:@main/python/pyxattr",
			"zoi:@core/git",
			"zoi:@main/python/tornado",
		},
	},
})

local src = "bup-" .. version
-- The commit of the 0.34.1 tag.
local tag_commit = "cb44e4d6915d5351379ed4766597439079fceffd"
local tag_date = "2026-11-16 19:41:33 +0000"

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			sed -e 's|-Werror||' -i configure GNUmakefile
			# git archive fills these in; Debian's tarball has them empty.
			sed -e "s/[$]Format:%H[$]/$COMMIT/" -e "s/[$]Format:%ci[$]/$DATE/" -i lib/bup/source_info.py
			./configure
			make -j"$(nproc)"
		]],
			{ SRC = src, COMMIT = tag_commit, DATE = tag_date }
		)
	end)
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" PREFIX=/usr install]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged bup backs a directory up into a new repository and
	-- restores it.
	sh.run(
		[[
		test -x "$ROOT/usr/bin/bup"
		export BUP_DIR="$PWD/bup-test/repo" HOME="$PWD/bup-test/home"
		export GIT_AUTHOR_NAME=zoi GIT_AUTHOR_EMAIL=zoi@localhost GIT_COMMITTER_NAME=zoi GIT_COMMITTER_EMAIL=zoi@localhost
		rm -rf bup-test && mkdir -p bup-test/data/sub bup-test/home
		echo hello > bup-test/data/a.txt
		head -c 300000 /dev/urandom > bup-test/data/sub/b.bin
		"$ROOT/usr/bin/bup" --version | grep -F "$VER"
		test -f "$ROOT/usr/share/man/man1/bup-save.1"
		"$ROOT/usr/bin/bup" init
		"$ROOT/usr/bin/bup" index bup-test/data
		"$ROOT/usr/bin/bup" save -n zoi bup-test/data
		"$ROOT/usr/bin/bup" restore -C bup-test/out "/zoi/latest$PWD/bup-test/data/"
		cmp bup-test/data/a.txt bup-test/out/a.txt
		cmp bup-test/data/sub/b.bin bup-test/out/sub/b.bin
		# bup web serves the backup's listing (on a free loopback port).
		port="$(python3 -c 'import socket; s = socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])')"
		"$ROOT/usr/bin/bup" web "127.0.0.1:$port" &
		web=$!
		ok=
		for _ in $(seq 50); do
			if python3 -c 'import sys, urllib.request; sys.exit(b"zoi" not in urllib.request.urlopen(sys.argv[1]).read())' \
				"http://127.0.0.1:$port/" 2>/dev/null; then
				ok=1
				break
			fi
			sleep 0.2
		done
		kill "$web"
		test -n "$ok"
	]],
		{ VER = version }
	)
	return true
end
