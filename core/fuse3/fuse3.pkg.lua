local version = ZOI.VERSION or "3.18.3"
local sha512 = "dba76ea2e12ab02c7cc58363e085929177ed17f525b41e194b06149ec16ed7d76f7686f695226e399289751af6e36572b60c1d8c512fd78f4070f005b162bb64"
-- The release tarball. libfuse 3 releases are signed with signify, not
-- OpenPGP, so the tarball is pinned by hash; the hash matches Gentoo's
-- Manifest, and the signify signature was checked against upstream's
-- signify/fuse-3.18.pub when it was pinned. (Arch Linux builds GitHub's
-- archive of the tag, unsigned.)

metadata({
	name = "fuse3",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Interface for userspace programs to export a filesystem to the Linux kernel",
	website = "https://github.com/libfuse/libfuse",
	git = "https://github.com/libfuse/libfuse",
	license = "GPL-2.0-only AND LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Miklos Szeredi, Nikolaus Rath, Bernd Schubert and the libfuse contributors",
		website = "https://github.com/libfuse/libfuse",
	},
	-- main:   libfuse 3 and its mount helpers
	-- common: /etc/fuse.conf, which fuse2 reads too
	sub_packages = { "main", "common" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fusermount3", "mount.fuse3" },
		common = {},
	},
	sub_provides = {
		main = { "libfuse3.so" },
		common = {},
	},
	sub_backup = {
		main = {},
		common = { "${usrroot}/etc/fuse.conf" },
	},
	-- core/fuse-common was a package of its own.
	-- Zoi before 1.35.5 only knows `replaces`, and moves it to the whole
	-- package.
	replaces = { "@core/fuse-common<=3.18.3" },
	sub_replaces = {
		common = { "@core/fuse-common<=3.18.3" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libfuse3.so.4" },
			hints = { dnf = "fuse3-libs", pacman = "fuse3" },
		},
	},
	tags = { "c", "library", "filesystem", "fuse" },
	sources = {
		{
			url = "https://github.com/libfuse/libfuse/releases/download/fuse-" .. version .. "/fuse-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/liburing",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/numactl",
					"zoi:@core/pkgconf",
					-- udev.pc, for the udev rules directory
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fuse3:common",
					"zoi:@core/glibc",
					"zoi:@core/liburing",
					"zoi:@core/numactl",
				},
			},
			common = {},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- build() runs again for every sub-package in the same build directory;
	-- the first run builds everything.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	-- Options follow Arch Linux's PKGBUILD (arch-meson defaults), with
	-- io_uring support through liburing and numactl. Two differences:
	-- useroot=false, because the install script's chown/mknod need a root
	-- build (Arch builds under fakeroot); fusermount3 is made setuid in
	-- package() instead and the /dev node Arch deletes is never created.
	-- libiconv (an Arch makedepend) is left out: glibc provides iconv().
	cmd(
		[[
		meson setup "fuse-$VER" build \
			--prefix=/usr \
			--libexecdir=lib \
			--sbindir=bin \
			--buildtype=plain \
			--auto-features=enabled \
			--wrap-mode=nodownload \
			-Db_pie=true \
			-Duseroot=false
		meson compile -C build -j"$(nproc)"
		touch .zoi-built
	]],
		opts
	)
end

function package(args)
	if args and args.sub == "common" then
		cmd([[install -Dm644 "fuse-$VER/util/fuse.conf" -t "$ROOT/etc/"]], opts)
		zlicense("fuse-" .. version .. "/GPL2.txt")
		return
	end

	cmd(
		[[
		meson install -C build --destdir "$ROOT"
		# As Arch Linux: no SysV init script, and /etc/fuse.conf is in
		# the common sub-package.
		rm -r "$ROOT/etc/init.d"
		rm "$ROOT/etc/fuse.conf"
		# fusermount3 mounts for unprivileged users: setuid root, as the
		# upstream install script makes it (Zoi keeps the bit on system
		# installs).
		chmod 4755 "$ROOT/usr/bin/fusermount3"
		test -e "$ROOT/usr/lib/udev/rules.d/99-fuse3.rules"
	]],
		opts
	)

	zlicense("fuse-" .. version .. "/LICENSE")
	zlicense("fuse-" .. version .. "/GPL2.txt")
	zlicense("fuse-" .. version .. "/LGPL2.txt")
end

function test(args)
	if args and args.sub == "common" then
		cmd([[test -s "$ROOT/etc/fuse.conf"]], opts)
		return true
	end
	cmd(
		[[
		"$ROOT/usr/bin/fusermount3" --version
		# mount.fuse3 has no --version/--help (it exits 1 with a usage).
		test -x "$ROOT/usr/bin/mount.fuse3"
		test -e "$ROOT/usr/lib/libfuse3.so"
		test -u "$ROOT/usr/bin/fusermount3"
	]],
		opts
	)
	return true
end
