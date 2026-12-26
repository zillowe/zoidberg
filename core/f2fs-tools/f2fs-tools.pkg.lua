local version = ZOI.VERSION or "1.17.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream publishes no release tarball (only signed git tags, by Jaegeuk
-- Kim D3452A79D8C2B4EAC656F4224014A87E824850D2 as in Arch Linux's
-- validpgpkeys), so this is kernel.org's cgit archive of the tag. The hash
-- matches the one Gentoo records for the same archive (sys-fs/f2fs-tools
-- Manifest).
local sha512 =
	"9f1fd3c8f98fa947ce250a8284335126d6a5d96521084caa700344ea2a3b9a398be98a653da92ddec65fc282b34a6ceb03074c3def677e022643f637fbaf5e9a"

-- As Arch Linux builds it, with lz4 compression. Upstream has no test
-- suite that runs without a kernel and root. Rocky Linux does not ship
-- f2fs-tools.

metadata({
	name = "f2fs-tools",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Tools for Flash-Friendly File System (F2FS)",
	website = "https://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git/about/",
	git = "https://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git",
	-- As Arch Linux: the tools are GPL-2.0, lib/ and include/ dual-licensed.
	license = "GPL-2.0-only AND (GPL-2.0-only OR LGPL-2.1-only)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jaegeuk Kim and the f2fs-tools contributors",
		website = "https://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git",
	},
	bins = {
		"defrag.f2fs",
		"dump.f2fs",
		"f2fs_io",
		"f2fscrypt",
		"f2fslabel",
		"fibmap.f2fs",
		"fsck.f2fs",
		"inject.f2fs",
		"mkfs.f2fs",
		"parse.f2fs",
		"resize.f2fs",
		"sload.f2fs",
	},
	provides = { "libf2fs.so", "libf2fs_format.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "mkfs.f2fs" },
		hints = { dnf = "f2fs-tools", pacman = "f2fs-tools" },
	},
	tags = { "c", "cli", "filesystem", "f2fs" },
	sources = {
		{
			url = "https://git.kernel.org/pub/scm/linux/kernel/git/jaegeuk/f2fs-tools.git/snapshot/f2fs-tools-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/libselinux",
					"zoi:@core/libtool",
					"zoi:@core/lz4",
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
			"zoi:@core/libselinux",
			"zoi:@core/lz4",
			"zoi:@core/util-linux:libs",
		},
	},
})

local src = "f2fs-tools-" .. version

function prepare()
	-- The tag archive has no generated build system (as Arch Linux).
	sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
end

function build()
	-- Arch Linux's options, with the libraries asked for by name: lz4 for
	-- compression (libuuid and libblkid are found by configure), and
	-- neither SELinux nor LZO.
	autotools.configure(src, {
		"--sbindir=/usr/bin",
		"--disable-static",
		"--with-lz4",
		"--without-lzo2",
		"--with-selinux",
	})
	autotools.make(src)
end

function package()
	autotools.install(src, { "sbindir=/usr/bin" })
	-- Libtool archives are not shipped (as with Arch's !libtool).
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged tools, unprivileged on an image file: mkfs.f2fs formats
	-- it with a label, fsck.f2fs checks it, and dump.f2fs reads the label
	-- back from the superblock.
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		b="$ROOT/usr/bin"
		w="$(mktemp -d "$PWD/f2fs-test.XXXXXX")"
		truncate -s 256M "$w/fs.img"
		"$b/mkfs.f2fs" -f -l ZOITEST "$w/fs.img"
		"$b/fsck.f2fs" "$w/fs.img"
		"$b/dump.f2fs" -d 1 "$w/fs.img" 2>&1 | grep -q 'volum_name.*ZOITEST'
		rm -rf "$w"
	]])
	return true
end
