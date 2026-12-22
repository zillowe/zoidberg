local version = ZOI.VERSION or "0.2.1"
-- Upstream's release tarball (named catatonit.tar.xz for every release),
-- checked against its signature with Aleksa Sarai's key, the one Arch Linux
-- lists. The hash matches Arch Linux's PKGBUILD (sha256; Fedora and Alpine
-- build GitHub's tag archive instead).
local sha256 = "9950425501af862e12f618bdc930ea755c46db6a16072a1462b4fc93b2bd59bc"
local signing_keys = { "5F36C6C61B5460124A75F5A69E18AA267DDB8DB4" }

-- catatonit, the tiny init for containers, as Arch Linux builds it: podman
-- runs it as PID 1 of `podman run --init` containers and of its rootless
-- pause process, from /usr/lib/podman/catatonit (containers-common's
-- init_path).

metadata({
	name = "catatonit",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A container init that is so simple it's effectively brain-dead",
	website = "https://github.com/openSUSE/catatonit",
	git = "https://github.com/openSUSE/catatonit",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aleksa Sarai and SUSE",
		website = "https://github.com/openSUSE/catatonit",
	},
	bins = { "catatonit" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "catatonit" },
		hints = { dnf = "catatonit", pacman = "catatonit", apt = "catatonit" },
	},
	tags = { "c", "containers", "init" },
	sources = {
		{
			url = "https://github.com/openSUSE/catatonit/releases/download/v" .. version .. "/catatonit.tar.xz",
			name = "catatonit-" .. version .. ".tar.xz",
			sha256 = sha256,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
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

local src = "catatonit-" .. version
-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { SRC = src, VER = version } }

function build()
	-- Arch Linux runs autoreconf because it once built the tag archive; the
	-- release tarball ships configure, which is regenerated only if missing.
	cmd(
		[[
		cd "$SRC"
		[ -x configure ] || autoreconf -fi
		./configure --prefix=/usr
		make V=1
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "$SRC" PREFIX=/usr DESTDIR="$ROOT" install
		# Where podman looks for it (containers.conf's init_path).
		install -dm755 "$ROOT/usr/lib/podman"
		ln -s ../../bin/catatonit "$ROOT/usr/lib/podman/catatonit"
	]],
		opts
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- No test suite upstream: the staged init reports its version, then
	-- (outside a PID namespace, as a child subreaper) runs a command and
	-- passes its exit code on.
	cmd(
		[[
		c="$ROOT/usr/bin/catatonit"
		"$c" --version | grep -qF "$VER"
		test -x "$ROOT/usr/lib/podman/catatonit"
		"$c" -- true
		set +e
		"$c" -- sh -c 'exit 7'
		rc=$?
		set -e
		test "$rc" -eq 7
	]],
		opts
	)
	return true
end
