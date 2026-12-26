local version = ZOI.VERSION or "7.3"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"27d54320db97388721709bf359e0bbe18b22551f3839696725d474a8b8e55c3081024c2be1965e5b42a2cb149ac7b78743ded4b774a2b30e98b42df8932c72f8"
-- Release signing key (David Sterba), as listed by Arch Linux. The key file
-- is keyserver.ubuntu.com's current copy: the one in Arch Linux's repository
-- expired in 2024, before this release was signed.
local signing_key = "F2B41200C54EFB30380C1756C565D5F9D76D583B"

-- As Arch Linux builds it: libgcrypt for checksums, the Python bindings of
-- libbtrfsutil, bash completion, its mkinitcpio hooks and monthly scrub
-- timer (files/), and its run of upstream's tests that need no root. Rocky
-- Linux does not ship btrfs-progs.

metadata({
	name = "btrfs-progs",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		-- The release tarball (Arch Linux builds the signed git tag; the
		-- tarball is the same release, signed by the same key).
		{
			url = {
				"https://cdn.kernel.org/pub/linux/kernel/people/kdave/btrfs-progs/btrfs-progs-v" .. version .. ".tar.xz",
				"https://mirrors.edge.kernel.org/pub/linux/kernel/people/kdave/btrfs-progs/btrfs-progs-v" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/linux/kernel/people/kdave/btrfs-progs/btrfs-progs-v" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://cdn.kernel.org/pub/linux/kernel/people/kdave/btrfs-progs/btrfs-progs-v" .. version .. ".tar.sign",
				"https://mirrors.edge.kernel.org/pub/linux/kernel/people/kdave/btrfs-progs/btrfs-progs-v" .. version .. ".tar.sign",
				"https://www.kernel.org/pub/linux/kernel/people/kdave/btrfs-progs/btrfs-progs-v" .. version .. ".tar.sign",
			},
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
					"zoi:@core/asciidoc",
					"zoi:@core/e2fsprogs",
					-- one of upstream's tests (mkswapfile)
					"zoi:@core/file",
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

local src = "btrfs-progs-v" .. version

function build()
	-- The release tarball ships a generated configure; autogen.sh runs
	-- only when it does not.
	sh.run([[cd "$SRC" && { [ -x configure ] || ./autogen.sh; }]], { SRC = src })
	autotools.configure(src, { "--with-crypto=libgcrypt" })
	autotools.make(src)
end

function package()
	autotools.install(src, { "install_python" })
	sh.run(
		[[
		install -Dm644 "$SRC/btrfs-completion" "$ROOT/usr/share/bash-completion/completions/btrfs"
		files="$PKGLUADIR/files"
		install -Dm644 "$files/initcpio-install-btrfs" "$ROOT/usr/lib/initcpio/install/btrfs"
		install -Dm644 "$files/initcpio-hook-btrfs" "$ROOT/usr/lib/initcpio/hooks/btrfs"
		install -Dm644 "$files/btrfs-scrub@.service" "$ROOT/usr/lib/systemd/system/btrfs-scrub@.service"
		install -Dm644 "$files/btrfs-scrub@.timer" "$ROOT/usr/lib/systemd/system/btrfs-scrub@.timer"
	]],
		{ SRC = src }
	)

	-- Arch Linux's btrfs-progs.install only prints notices for upgrades
	-- from 2012-2016 releases, which never existed in Zoidberg.
	zdoc(src .. "/README.md")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/libbtrfsutil/COPYING", "COPYING.libbtrfsutil")
end

function test()
	-- Upstream's tests as Arch Linux runs them: every test that needs root
	-- (one using the sudo helper, mounting or preparing a device) is
	-- removed, and the rest run in order (fsck, in both modes, mkfs, misc,
	-- cli and fuzz suites). Arch finds them with ripgrep; grep here. As
	-- root the suites want the kernel's btrfs module loaded, which none of
	-- the remaining tests use and a container cannot do.
	sh.run(
		[[
		cd "$SRC"
		grep -rlE --include='*.sh' -e SUDO_HELPER -e mount -e prepare_test tests |
			xargs -n1 dirname | grep 'tests/' | sort -u | xargs rm -r
		sed -i 's/run_check $SUDO_HELPER modprobe btrfs$/true/' tests/common
		make -j1 -C tests test
	]],
		{ SRC = src }
	)
	-- Then the staged tools, unprivileged on an image file: mkfs.btrfs makes
	-- a file system holding a directory, btrfs check finds it consistent,
	-- and btrfs restore reads the directory back out of it.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		b="$ROOT/usr/bin"
		"$b/btrfs" --version | grep -F "v$VER"
		w="$(mktemp -d "$PWD/btrfs-test.XXXXXX")"
		mkdir -p "$w/in/sub"
		printf 'zoi\n' > "$w/in/a.txt"
		seq 1 10000 > "$w/in/sub/numbers"
		truncate -s 256M "$w/fs.img"
		"$b/mkfs.btrfs" -q -L zoi-test --rootdir "$w/in" "$w/fs.img"
		"$b/btrfs" check "$w/fs.img"
		"$b/btrfs" inspect-internal dump-super "$w/fs.img" |
			awk '$1 == "label" && $2 == "zoi-test" { ok = 1 } END { exit !ok }'
		mkdir "$w/out"
		"$b/btrfs" restore "$w/fs.img" "$w/out"
		diff -r "$w/in" "$w/out"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
