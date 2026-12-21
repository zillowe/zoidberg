local version = ZOI.VERSION or "2026.11.30"
local once = REQUIRE("once")
-- The release tarball (Arch Linux builds the git tag). Upstream does not
-- sign it; the hash matches Gentoo's Manifest (sys-fs/ntfs3g).
local sha512 = "059f06894f5b7a35482cd3d53cbfb63fb255114525aa3a35b63e58e6d3df66efeb933ade950511dbe78a0813165b3f10311c83976a5f47d49ceb3de0658f3bc9"

metadata({
	name = "ntfs-3g",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NTFS filesystem driver and utilities",
	website = "https://github.com/tuxera/ntfs-3g",
	git = "https://github.com/tuxera/ntfs-3g",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tuxera and the NTFS-3G contributors",
		website = "https://github.com/tuxera/ntfs-3g",
	},
	-- Split as Arch Linux: the FUSE driver (main), the userspace tools
	-- (progs, Arch's ntfsprogs) and the library (libs, Arch's libntfs-3g,
	-- with its headers).
	sub_packages = { "main", "progs", "libs" },
	main_subs = { "main", "progs" },
	bins = {
		"lowntfs-3g",
		"mount.lowntfs-3g",
		"mount.ntfs",
		"mount.ntfs-3g",
		"ntfs-3g",
		"ntfs-3g.probe",
	},
	sub_bins = {
		progs = {
			"mkfs.ntfs",
			"mkntfs",
			"ntfscat",
			"ntfsclone",
			"ntfscluster",
			"ntfscmp",
			"ntfscp",
			"ntfsdecrypt",
			"ntfsfix",
			"ntfsinfo",
			"ntfslabel",
			"ntfsls",
			"ntfsrecover",
			"ntfsresize",
			"ntfssecaudit",
			"ntfstruncate",
			"ntfsundelete",
			"ntfsusermap",
			"ntfswipe",
		},
		libs = {},
	},
	sub_provides = {
		progs = { "ntfsprogs" },
		libs = { "libntfs-3g.so" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own packages stand in for these.
	sub_compat = {
		main = {
			commands = { "ntfs-3g" },
			hints = { dnf = "ntfs-3g", pacman = "ntfs-3g" },
		},
		progs = {
			commands = { "mkntfs" },
			hints = { dnf = "ntfsprogs", pacman = "ntfsprogs" },
		},
		libs = {
			libs = { "libntfs-3g.so.92" },
			hints = { dnf = "ntfs-3g-libs", pacman = "libntfs-3g" },
		},
	},
	tags = { "c", "cli", "filesystem", "ntfs", "fuse" },
	sources = {
		{
			url = "https://download.tuxera.com/opensource/ntfs-3g_ntfsprogs-" .. version .. ".tgz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fuse2",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/libgcrypt",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fuse2",
					"zoi:@core/glibc",
					"zoi:@core/ntfs-3g:libs",
				},
			},
			progs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/libgcrypt",
					"zoi:@core/ntfs-3g:libs",
					"zoi:@core/util-linux:libs",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- Once: every sub-package's run calls prepare() and build().
	once.run("prepared", function()
		cmd(
			[[
			# As Arch Linux: the mount helpers go to /usr/bin, not /sbin.
			cd "ntfs-3g-$VER"
			sed 's|$(DESTDIR)/sbin|$(DESTDIR)/usr/bin|' -i ntfsprogs/Makefile.in src/Makefile.in
		]],
			opts
		)
	end)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (with the system libfuse2). The
	-- release tarball ships configure, so Arch's autoreconf is not needed.
	once.run("built", function()
		cmd(
			[[
			cd "ntfs-3g-$VER"
			./configure \
				--prefix=/usr \
				--exec-prefix=/usr \
				--sbindir=/usr/bin \
				--mandir=/usr/share/man \
				--disable-ldconfig \
				--disable-static \
				--with-fuse=external \
				--enable-xattr-mappings \
				--enable-posix-acls \
				--enable-extras \
				--enable-crypto
			make
		]],
			opts
		)
	end)
end

-- Arch Linux's _install: installs one part of the tree into the staged root.
local function install_dir(dir)
	cmd(
		[[
		make -C "ntfs-3g-$VER/$DIR" \
			DESTDIR="$ROOT" \
			rootbindir=/usr/bin \
			rootsbindir=/usr/bin \
			rootlibdir=/usr/lib \
			install
		# Libtool archives are not shipped (as with Arch's !libtool).
		if [ -d "$ROOT/usr/lib" ]; then
			find "$ROOT/usr/lib" -name '*.la' -delete
		fi
	]],
		{ check = true, env = { VER = version, DIR = dir } }
	)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" or sub == "" then
		install_dir("src")
		cmd([[ln -s ntfs-3g "$ROOT/usr/bin/mount.ntfs"]], opts)
	elseif sub == "progs" then
		install_dir("ntfsprogs")
		-- The man page of a tool that is not installed.
		cmd([[rm "$ROOT/usr/share/man/man8/ntfsfallocate.8"]], opts)
	elseif sub == "libs" then
		install_dir("include")
		install_dir("libntfs-3g")
	end

	zlicense("ntfs-3g-" .. version .. "/COPYING")
end

function test(args)
	-- Runs once per sub-package, with `$ROOT` at that sub-package's staged
	-- files; the programs load the library from the build tree.
	local sub = (args and args.sub) or "main"
	local script
	if sub == "main" or sub == "" then
		-- Mounting needs FUSE; the driver reports its version in its usage.
		script = [[
		export LD_LIBRARY_PATH="$PWD/ntfs-3g-$VER/libntfs-3g/.libs"
		out="$("$ROOT/usr/bin/ntfs-3g" --help 2>&1 || true)"
		printf '%s\n' "$out" | grep -F "$VER"
		test -L "$ROOT/usr/bin/mount.ntfs"
		]]
	elseif sub == "progs" then
		-- Formats an image file with mkntfs and reads it back.
		script = [[
		export LD_LIBRARY_PATH="$PWD/ntfs-3g-$VER/libntfs-3g/.libs"
		truncate -s 64M ntfs-test.img
		"$ROOT/usr/bin/mkntfs" -F -f -q -L ZOITEST ntfs-test.img
		"$ROOT/usr/bin/ntfslabel" ntfs-test.img | grep -F ZOITEST
		"$ROOT/usr/bin/ntfsfix" -n ntfs-test.img
		"$ROOT/usr/bin/ntfsinfo" -m ntfs-test.img >/dev/null
		rm -f ntfs-test.img
		]]
	else
		script = [[
		test -e "$ROOT/usr/lib/libntfs-3g.so"
		test -f "$ROOT/usr/include/ntfs-3g/volume.h"
		test -f "$ROOT/usr/lib/pkgconfig/libntfs-3g.pc"
		]]
	end
	cmd(script, opts)
	return true
end
