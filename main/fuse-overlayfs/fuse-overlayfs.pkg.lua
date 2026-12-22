local version = ZOI.VERSION or "1.18"
-- Upstream publishes no tarball; Arch Linux builds the signed tag from git.
-- This is GitHub's archive of the v1.18 tag, pinned by hash; it matches
-- Alpine Linux's APKBUILD (sha512). Fedora is still at 1.17; 1.18 fixes
-- CVE-2026-52791.
local sha512 =
	"350451669a7195d854ad01f734079301c6b833e9666442d1a8217d0ff33fc29365265dd7112f23b482823065fc48602b27ca300926afa27777d925672ff21c5d"

-- fuse-overlayfs, overlayfs in user space (FUSE 3), as Arch Linux builds it,
-- with its manual page from go-md2man. Rootless podman uses the kernel's
-- overlayfs now; this is the storage driver for kernels or file systems
-- where that does not work (Arch Linux lists it as podman's optional
-- dependency).

metadata({
	name = "fuse-overlayfs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "FUSE implementation for overlayfs",
	website = "https://github.com/containers/fuse-overlayfs",
	git = "https://github.com/containers/fuse-overlayfs",
	-- The program is GPL-2.0-or-later; the gnulib modules linked in (lib/)
	-- are GPL-3.0-or-later (Fedora licenses the whole as GPL-3.0-or-later).
	license = "GPL-2.0-or-later AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Giuseppe Scrivano and the fuse-overlayfs contributors",
		website = "https://github.com/containers/fuse-overlayfs",
	},
	bins = { "fuse-overlayfs" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "fuse-overlayfs" },
		hints = { dnf = "fuse-overlayfs", pacman = "fuse-overlayfs", apt = "fuse-overlayfs" },
	},
	tags = { "c", "containers", "filesystem", "fuse" },
	sources = {
		{
			url = "https://github.com/containers/fuse-overlayfs/archive/v"
				.. version
				.. "/fuse-overlayfs-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/go-md2man",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fuse3",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
		},
	},
})

local src = "fuse-overlayfs-" .. version
-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { SRC = src, VER = version } }

function build()
	-- The tag archive has no configure: generated as Arch Linux does.
	cmd(
		[[
		cd "$SRC"
		autoreconf -vfis
		./configure --prefix=/usr --sbindir=/usr/bin
		make
	]],
		opts
	)
end

function package()
	cmd([[make -C "$SRC" DESTDIR="$ROOT" install]], opts)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's checks (as Arch Linux's check(); the mount tests need FUSE
	-- and are skipped without it), then the staged program and its page.
	cmd(
		[[
		make -C "$SRC" check
		"$ROOT/usr/bin/fuse-overlayfs" --version | grep -qF "fuse-overlayfs: version $VER"
		test -s "$ROOT/usr/share/man/man1/fuse-overlayfs.1"
	]],
		opts
	)
	return true
end
