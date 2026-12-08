local version = ZOI.VERSION or "2.1.1795877850+b82d612"
local commit = "b82d612fe6d4d9901e63cb9fb9d7ddd201b03180"
local sha512 = "b8df2c0ce3528b8c8b9a9ab9279a6c232bbd6be2dab2e15b11db25653ea8f36274b504dfb19762c255572070e4360800359d77d19b2f3e0f94514dc102b4d07a"
-- LuaJIT is a rolling release: the v2.1 branch is never tagged, and each
-- commit's version is 2.1.<commit time>. As Arch Linux, this builds the
-- commit above; the source is GitHub's archive of it, pinned by hash. The
-- hash matches Arch's PKGBUILD (sha256 and b2), and the archive's files
-- were checked against the commit (only .relver differs: git archive fills
-- in the commit time there).
local relver = string.match(version, "^%d+%.%d+%.(%d+)") or "1795877850"

metadata({
	name = "luajit",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Just-in-time compiler and drop-in replacement for Lua 5.1",
	website = "https://luajit.org/",
	git = "https://github.com/LuaJIT/LuaJIT",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mike Pall",
		website = "https://luajit.org/",
	},
	bins = { "luajit" },
	provides = { "libluajit-5.1.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libluajit-5.1.so.2" },
		hints = { dnf = "luajit", pacman = "luajit" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "runtime", "jit", "lua" },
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
			"zoi:@core/gcc:libgcc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { COMMIT = commit, SHA512 = sha512, RELVER = relver },
}

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/LuaJIT/LuaJIT/archive/$COMMIT.tar.gz" \
			-o "LuaJIT-$COMMIT.tar.gz"
		echo "$SHA512  LuaJIT-$COMMIT.tar.gz" | sha512sum -c -
		tar -xf "LuaJIT-$COMMIT.tar.gz"
		# As Arch Linux: the version must match the packaged commit.
		test "$RELVER" = "$(cat "LuaJIT-$COMMIT/.relver")"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: an amalgamated build with the
	-- interpreter linked to the shared library, and no stripping here.
	cmd(
		[[
		cd "LuaJIT-$COMMIT"
		make amalg PREFIX=/usr BUILDMODE=dynamic TARGET_STRIP=" @:"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "LuaJIT-$COMMIT" DESTDIR="$ROOT" PREFIX=/usr install
	]],
		opts
	)

	zlicense("LuaJIT-" .. commit .. "/COPYRIGHT")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libluajit-5.1.so"
		test -e "$ROOT/usr/include/luajit-2.1/lua.h"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/luajit" -v
	]],
		opts
	)
	return true
end
