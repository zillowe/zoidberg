local version = ZOI.VERSION or "540.1.linux3"
local sh = REQUIRE("sh")
-- Apple's tools ported to Linux; the porter's site is gone, so this is
-- Fedora's copy of the tarball, pinned by hash: the sha512 is also Alpine
-- Linux's APKBUILD's.
local sha512 =
	"3d88fcdec4bfd32a75b6dc75899748d8585371b641be86cfdfe54ade738a0612662dd008c1506c7e216325303217d0b5f188a9c4fdccfb48b2ce50333f212d9e"
local md5 = "0435afc389b919027b69616ad1b05709"

-- Makes and checks HFS+ file systems, those of older Macs: mkfs.hfsplus and
-- fsck.hfsplus, which partition managers use. With Fedora's patches
-- (patches/). Linux only writes to HFS+ without a journal, which is how
-- mkfs.hfsplus makes it. The code is from 2012 and not maintained: do not
-- check file systems you do not trust.

metadata({
	name = "hfsplus-tools",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools to create and check Apple HFS+ file systems",
	website = "https://src.fedoraproject.org/rpms/hfsplus-tools",
	license = "APSL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Apple Inc.",
		website = "https://opensource.apple.com/",
	},
	bins = { "fsck.hfs", "fsck.hfsplus", "mkfs.hfsplus" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "fsck.hfsplus", "mkfs.hfsplus" },
		hints = { dnf = "hfsplus-tools", apt = "hfsprogs" },
	},
	tags = { "c", "filesystem", "macos", "cli" },
	sources = {
		{
			url = "https://src.fedoraproject.org/repo/pkgs/hfsplus-tools/diskdev_cmds-"
				.. version
				.. ".tar.gz/"
				.. md5
				.. "/diskdev_cmds-"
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
					"zoi:@core/gcc",
					"zoi:@core/linux/api-headers",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/openssl",
		},
	},
})

local src = "diskdev_cmds-" .. version

function prepare()
	sh.run([[
		cd "$SRC"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
		sed -i 's/[Ff]sck_hfs/fsck.hfsplus/g' fsck_hfs.tproj/fsck_hfs.8
		sed -i 's/[Nn]ewfs_hfs/mkfs.hfsplus/g' newfs_hfs.tproj/newfs_hfs.8
	]], { SRC = src })
end

function build()
	-- C as it was when this was written.
	sh.run([[
		cd "$SRC"
		export CFLAGS="${CFLAGS:-} -std=gnu17 -fno-strict-aliasing"
		make CC=gcc LDFLAGS="${LDFLAGS:-}"
	]], { SRC = src })
end

function package()
	sh.run([[
		cd "$SRC"
		b="$ROOT/usr/bin"
		m="$ROOT/usr/share/man/man8"
		install -Dm755 newfs_hfs.tproj/newfs_hfs "$b/mkfs.hfsplus"
		install -Dm755 fsck_hfs.tproj/fsck_hfs "$b/fsck.hfsplus"
		ln -s fsck.hfsplus "$b/fsck.hfs"
		install -Dm644 newfs_hfs.tproj/newfs_hfs.8 "$m/mkfs.hfsplus.8"
		install -Dm644 fsck_hfs.tproj/fsck_hfs.8 "$m/fsck.hfsplus.8"
		install -Dm644 "$PKGLUADIR/files/APSL-2.0.txt" "$ROOT/usr/share/licenses/hfsplus-tools/APSL-2.0.txt"
	]], { SRC = src })
end

function test()
	-- Upstream has no tests. A file system made in a file is found clean,
	-- with its name.
	sh.run([[
		rm -f hfs.img
		truncate -s 32M hfs.img
		"$ROOT/usr/bin/mkfs.hfsplus" -v ZoiTest hfs.img
		"$ROOT/usr/bin/fsck.hfsplus" -n -f hfs.img 2>&1 | tee hfs.log
		grep -q 'ZoiTest appears to be OK' hfs.log
	]])
	return true
end
