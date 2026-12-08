local version = ZOI.VERSION or "2.3.2"
local sha512 = "c22dd6bd6074f521959d31c3c9adbccec5a039029ca818df8345c7572f5b29b4b7b813e9ce4336cc0d600095130a709f7cbf7f88765a7a1e6894b16701d1fcd9"
-- Upstream publishes no release tarball or signature, only git tags; this
-- is GitLab's archive of the tag (the source Arch Linux uses), pinned by
-- hash. The hash matches Arch Linux's PKGBUILD (sha512).

metadata({
	name = "tree",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A directory listing program displaying a depth indented list of files",
	website = "https://oldmanprogrammer.net/source.php?dir=projects/tree",
	git = "https://gitlab.com/OldManProgrammer/unix-tree",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steve Baker",
		website = "https://oldmanprogrammer.net",
	},
	bins = { "tree" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "c", "cli", "ls", "filesystem" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- Where package() stages files: the system root in system scope; in user or
-- project scope the package's store directory (Zoi puts shims in front of
-- the programs there).
local function stage_root()
	if ZOI.scope == "system" then
		return LOCATION.ROOT
	end
	return LOCATION.PKGSTORE
end

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { DEST = stage_root(), VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://gitlab.com/OldManProgrammer/unix-tree/-/archive/$VER/unix-tree-$VER.tar.gz" \
			-o "unix-tree-$VER.tar.gz"
		echo "$SHA512  unix-tree-$VER.tar.gz" | sha512sum -c -
		tar -xf "unix-tree-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD: the plain Makefile.
	cmd([[make -C "unix-tree-$VER"]], opts)
end

function package()
	-- The Makefile has no DESTDIR support (its DESTDIR is the bin
	-- directory), so the staged prefix is passed instead, as Arch Linux does.
	cmd(
		[[
		make -C "unix-tree-$VER" \
			PREFIX="$DEST/usr" \
			MANDIR="$DEST/usr/share/man" \
			install
	]],
		opts
	)

	zlicense("unix-tree-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		mkdir -p tree-test/a/b
		touch tree-test/a/b/file
		"$ROOT/usr/bin/tree" --noreport tree-test | grep -q 'file'
		"$ROOT/usr/bin/tree" --version | grep -q "v$VER"
		rm -r tree-test
	]],
		opts
	)
	return true
end
