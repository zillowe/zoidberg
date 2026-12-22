local version = ZOI.VERSION or "3.6.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (configure already generated). Upstream signs
-- nothing; the hash matches Fedora's sources file (sha512). Arch Linux
-- builds the git tag and runs autogen.sh.
local sha512 =
	"99ee2eecdb0b21313b4aad11a6447eae428bbd2a17cf5014304ee40ee4257c5e67cae54c9dca1c5059e10634a1c418fb1ab376a3f75618c7746f311b27f66285"

-- A library for manipulating block devices, with a plugin per technology,
-- built and split as Arch Linux's libblockdev packages (every plugin, the
-- tools, the GObject introspection data, the Python overrides and the
-- gtk-doc API reference):
--   main:   libblockdev.so.3 and libbd_utils.so.3, their headers,
--           pkg-config files, introspection data, configuration and the API
--           reference
--   btrfs, crypto, dm, fs, loop, lvm, mdraid, mpath, nvme, part, smart,
--   swap:   one plugin each, with its header (Arch's libblockdev-<plugin>)
--   python: the GObject introspection overrides (Arch's python-libblockdev)
-- Differences from Arch Linux:
-- - No NVDIMM plugin (--without-nvdimm): it needs ndctl, which needs
--   iniparser and libtracefs that Zoidberg does not have, and upstream has
--   deprecated the plugin (udisks2 does not use it).
-- - Upstream's tests are not run: they are Python unittests (PyGObject)
--   that need root and real block devices; test() checks the staged
--   libraries and plugins instead.
-- The python sub-package needs PyGObject (@main/python/pygobject).

metadata({
	name = "libblockdev",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for manipulating block devices",
	website = "https://github.com/storaged-project/libblockdev",
	git = "https://github.com/storaged-project/libblockdev",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vratislav Podzimek, Vojtěch Trefný and the storaged project",
		website = "https://github.com/storaged-project",
	},
	sub_packages = {
		"main",
		"btrfs",
		"crypto",
		"dm",
		"fs",
		"loop",
		"lvm",
		"mdraid",
		"mpath",
		"nvme",
		"part",
		"smart",
		"swap",
		"python",
	},
	main_subs = { "main" },
	sub_bins = {
		main = {},
		btrfs = {},
		crypto = {},
		dm = {},
		fs = {},
		loop = {},
		lvm = { "lvm-cache-stats" },
		mdraid = {},
		mpath = {},
		nvme = {},
		part = {},
		smart = {},
		swap = {},
		python = {},
	},
	sub_provides = {
		main = { "libblockdev.so", "libbd_utils.so" },
		btrfs = { "libbd_btrfs.so" },
		crypto = { "libbd_crypto.so" },
		dm = { "libbd_dm.so" },
		fs = { "libbd_fs.so" },
		loop = { "libbd_loop.so" },
		lvm = { "libbd_lvm.so", "libbd_lvm-dbus.so" },
		mdraid = { "libbd_mdraid.so" },
		mpath = { "libbd_mpath.so" },
		nvme = { "libbd_nvme.so" },
		part = { "libbd_part.so" },
		smart = { "libbd_smart.so", "libbd_smartmontools.so" },
		swap = { "libbd_swap.so" },
		python = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/libblockdev/3/conf.d/00-default.cfg" },
		btrfs = {},
		crypto = {},
		dm = {},
		fs = {},
		loop = {},
		lvm = { "${usrroot}/etc/libblockdev/3/conf.d/10-lvm-dbus.cfg" },
		mdraid = {},
		mpath = {},
		nvme = {},
		part = {},
		smart = {},
		swap = {},
		python = {},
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
			libs = { "libblockdev.so.3", "libbd_utils.so.3" },
			hints = { dnf = "libblockdev", pacman = "libblockdev", apt = "libblockdev3" },
		},
	},
	tags = { "c", "library", "storage", "block-device" },
	sources = {
		{
			url = "https://github.com/storaged-project/libblockdev/releases/download/"
				.. version
				.. "/libblockdev-"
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
					"zoi:@core/btrfs-progs",
					"zoi:@core/cryptsetup:dev",
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/json-glib:dev",
					"zoi:@core/keyutils",
					"zoi:@core/kmod",
					"zoi:@core/libnvme",
					"zoi:@core/libyaml",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/make",
					"zoi:@core/nss",
					"zoi:@core/parted",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@main/libatasmart:dev",
					"zoi:@main/libbytesize:dev",
					"zoi:@main/volume_key:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/kmod",
					"zoi:@core/systemd:libs",
				},
				optional = {
					"zoi:@main/libblockdev:btrfs:for Btrfs support",
					"zoi:@main/libblockdev:crypto:for encryption support",
					"zoi:@main/libblockdev:dm:for device-mapper support",
					"zoi:@main/libblockdev:fs:for file system support",
					"zoi:@main/libblockdev:loop:for loop device support",
					"zoi:@main/libblockdev:lvm:for LVM support",
					"zoi:@main/libblockdev:mdraid:for MD RAID support",
					"zoi:@main/libblockdev:mpath:for multipath support",
					"zoi:@main/libblockdev:nvme:for NVMe support",
					"zoi:@main/libblockdev:part:for partitioning support",
					"zoi:@main/libblockdev:smart:for S.M.A.R.T. support",
					"zoi:@main/libblockdev:swap:for swap support",
					"zoi:@main/libblockdev:python:for the Python bindings",
				},
			},
			btrfs = {
				required = {
					"zoi:@core/btrfs-progs",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/libblockdev",
					"zoi:@main/libbytesize",
				},
			},
			crypto = {
				required = {
					"zoi:@core/cryptsetup:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/keyutils",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/nss",
					"zoi:@core/util-linux:libs",
					"zoi:@main/libblockdev",
					"zoi:@main/volume_key",
				},
			},
			dm = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@main/libblockdev",
				},
			},
			fs = {
				required = {
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/parted",
					"zoi:@core/util-linux:libs",
					"zoi:@main/libblockdev",
					"zoi:@main/libbytesize",
				},
				optional = {
					"zoi:@core/btrfs-progs:for Btrfs file systems",
					"zoi:@core/dosfstools:for VFAT file systems",
					"zoi:@core/exfatprogs:for exFAT file systems",
					"zoi:@core/f2fs-tools:for F2FS file systems",
					"zoi:@core/nilfs-utils:for NILFS file systems",
					"zoi:@core/ntfs-3g:for NTFS file systems",
					"zoi:@core/xfsprogs:for XFS file systems",
				},
			},
			loop = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@main/libblockdev",
				},
			},
			lvm = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-glib",
					"zoi:@core/libyaml",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@main/libblockdev",
					"zoi:@main/libbytesize",
				},
				optional = {
					"zoi:@core/lvm2:the lvm tools the plugin runs",
				},
			},
			mdraid = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					-- The plugin runs mdadm.
					"zoi:@core/mdadm",
					"zoi:@main/libblockdev",
					"zoi:@main/libbytesize",
				},
			},
			mpath = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@main/libblockdev",
				},
			},
			nvme = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libnvme",
					"zoi:@main/libblockdev",
				},
			},
			part = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/util-linux:libs",
					"zoi:@main/libblockdev",
				},
			},
			smart = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-glib",
					"zoi:@main/libatasmart",
					"zoi:@main/libblockdev",
				},
				optional = {
					"zoi:@core/smartmontools:for the smartmontools-based plugin",
				},
			},
			swap = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/util-linux:libs",
					"zoi:@main/libblockdev",
				},
			},
			python = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/python",
					"zoi:@main/libblockdev",
					"zoi:@main/libbytesize",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@main/python/pygobject",
		},
	},
})

local src = "libblockdev-" .. version

-- The files of each plugin sub-package (as Arch Linux's _pick lists); main
-- gets the rest.
local split = {
	btrfs = { "usr/include/blockdev/btrfs.h", "usr/lib/libbd_btrfs.*" },
	crypto = { "usr/include/blockdev/crypto.h", "usr/lib/libbd_crypto.*" },
	dm = { "usr/include/blockdev/dm.h", "usr/lib/libbd_dm.*" },
	-- libbd_fs.so runs vfat-resize.
	fs = {
		"usr/bin/vfat-resize",
		"usr/include/blockdev/fs.h",
		"usr/include/blockdev/fs",
		"usr/lib/libbd_fs.*",
	},
	loop = { "usr/include/blockdev/loop.h", "usr/lib/libbd_loop.*" },
	lvm = {
		"etc/libblockdev/3/conf.d/10-lvm-dbus.cfg",
		"usr/bin/lvm-cache-stats",
		"usr/include/blockdev/lvm.h",
		"usr/lib/libbd_lvm.*",
		"usr/lib/libbd_lvm-dbus.*",
	},
	mdraid = { "usr/include/blockdev/mdraid.h", "usr/lib/libbd_mdraid.*" },
	mpath = { "usr/include/blockdev/mpath.h", "usr/lib/libbd_mpath.*" },
	nvme = { "usr/include/blockdev/nvme.h", "usr/lib/libbd_nvme.*" },
	part = { "usr/include/blockdev/part.h", "usr/lib/libbd_part.*" },
	smart = { "usr/include/blockdev/smart.h", "usr/lib/libbd_smart*" },
	swap = { "usr/include/blockdev/swap.h", "usr/lib/libbd_swap.*" },
	python = { "usr/lib/python*" },
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--disable-static",
			"--without-nvdimm",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
	if sub == "main" then
		local others = {}
		for _, paths in pairs(split) do
			for _, path in ipairs(paths) do
				table.insert(others, path)
			end
		end
		files.remove(others)
	else
		files.keep(split[sub])
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		sh.run([[
			test -e "$ROOT/usr/lib/libblockdev.so.3"
			test -e "$ROOT/usr/lib/libbd_utils.so.3"
			test -s "$ROOT/usr/lib/girepository-1.0/BlockDev-3.0.typelib"
			test -f "$ROOT/etc/libblockdev/3/conf.d/00-default.cfg"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" blockdev blockdev-utils
		]])
	elseif sub == "python" then
		sh.run([[ls "$ROOT"/usr/lib/python3*/site-packages/gi/overrides/BlockDev.py >/dev/null]])
	else
		-- Each plugin is a shared library of its own, linked against
		-- libbd_utils.
		sh.run(
			[[
			found=0
			for lib in "$ROOT"/usr/lib/libbd_*.so.3; do
				readelf -d "$lib" | grep -q 'libbd_utils' && found=1
			done
			test "$found" = 1
			ls "$ROOT"/usr/include/blockdev/*.h >/dev/null
		]],
			{ SUB = sub }
		)
	end
	return true
end
