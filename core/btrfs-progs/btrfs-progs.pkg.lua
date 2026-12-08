local version = ZOI.VERSION or "7.3"
local sha512 =
	"27d54320db97388721709bf359e0bbe18b22551f3839696725d474a8b8e55c3081024c2be1965e5b42a2cb149ac7b78743ded4b774a2b30e98b42df8932c72f8"
-- Release signing key (David Sterba), as listed by Arch Linux. The key file
-- is keyserver.ubuntu.com's current copy: the one in Arch Linux's repository
-- expired in 2024, before this release was signed.
local signing_key = "F2B41200C54EFB30380C1756C565D5F9D76D583B"

metadata({
	name = "btrfs-progs",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Btrfs filesystem utilities",
	website = "https://btrfs.readthedocs.io",
	git = "https://git.kernel.org/pub/scm/linux/kernel/git/kdave/btrfs-progs.git",
	-- The tools are GPL-2.0-only; libbtrfsutil is LGPL-2.1-or-later (Arch
	-- Linux lists GPL-2.0-only).
	license = "GPL-2.0-only AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Sterba and the btrfs-progs contributors",
		website = "https://github.com/kdave/btrfs-progs",
	},
	bins = {
		"btrfs",
		"btrfs-convert",
		"btrfs-find-root",
		"btrfs-image",
		"btrfs-map-logical",
		"btrfs-select-super",
		"btrfsck",
		"btrfstune",
		"fsck.btrfs",
		"mkfs.btrfs",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libbtrfs.so.0", "libbtrfsutil.so.1" },
		hints = { dnf = "libbtrfs libbtrfsutil", pacman = "btrfs-progs" },
	},
	tags = { "c", "cli", "filesystem", "btrfs" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/curl",
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc",
					"zoi:@core/libgcrypt",
					"zoi:@core/lzo",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/sphinx",
					"zoi:@core/python/sphinx-rtd-theme",
					"zoi:@core/systemd",
					"zoi:@core/util-linux",
					"zoi:@core/xmlto",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libgcrypt",
			"zoi:@core/lzo",
			"zoi:@core/systemd:libs",
			"zoi:@core/util-linux:libs",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
		optional = {
			"zoi:@core/python:for the libbtrfsutil Python bindings",
			"zoi:@core/e2fsprogs:for btrfs-convert",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- The release tarball (Arch Linux builds the signed git tag; the
	-- tarball is the same release, signed by the same key).
	cmd(
		[[
		fetch() {
			for base in \
				"https://cdn.kernel.org/pub/linux/kernel/people/kdave/btrfs-progs" \
				"https://mirrors.edge.kernel.org/pub/linux/kernel/people/kdave/btrfs-progs" \
				"https://www.kernel.org/pub/linux/kernel/people/kdave/btrfs-progs"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "btrfs-progs-v$VER.tar.xz"
		fetch "btrfs-progs-v$VER.tar.sign"
		echo "$SHA512  btrfs-progs-v$VER.tar.xz" | sha512sum -c -
		# kernel.org signs the uncompressed tar.
		xz -dk "btrfs-progs-v$VER.tar.xz"
	]],
		opts
	)
	local tar = "btrfs-progs-v" .. version .. ".tar"
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tar, tar .. ".sign", key) then
		error("bad upstream signature on " .. tar .. ".xz")
	end
	cmd(
		[[
		tar -xf "btrfs-progs-v$VER.tar"
		rm -f "btrfs-progs-v$VER.tar"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD. The release tarball ships a
	-- generated configure; autogen.sh runs only when it does not. Arch
	-- Linux's test suite run is left out: it needs ripgrep, liburing and
	-- libaio on the build host, and most of it needs real root.
	cmd(
		[[
		cd "btrfs-progs-v$VER"
		[ -x configure ] || ./autogen.sh
		./configure --prefix=/usr --with-crypto=libgcrypt
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "btrfs-progs-v$VER"
		make DESTDIR="$ROOT" install install_python

		install -Dm644 btrfs-completion "$ROOT/usr/share/bash-completion/completions/btrfs"

		files="$PKGLUADIR/files"
		install -Dm644 "$files/initcpio-install-btrfs" "$ROOT/usr/lib/initcpio/install/btrfs"
		install -Dm644 "$files/initcpio-hook-btrfs" "$ROOT/usr/lib/initcpio/hooks/btrfs"
		install -Dm644 "$files/btrfs-scrub@.service" "$ROOT/usr/lib/systemd/system/btrfs-scrub@.service"
		install -Dm644 "$files/btrfs-scrub@.timer" "$ROOT/usr/lib/systemd/system/btrfs-scrub@.timer"
	]],
		opts
	)

	-- Arch Linux's btrfs-progs.install only prints notices for upgrades
	-- from 2012-2016 releases, which never existed in Zoidberg.
	local src = "btrfs-progs-v" .. version
	zdoc(src .. "/README.md")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/libbtrfsutil/COPYING", "COPYING.libbtrfsutil")
end

function test()
	cmd([[LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/btrfs" --version]], opts)
	return true
end
