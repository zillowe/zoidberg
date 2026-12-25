local version = ZOI.VERSION or "4.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"3cc0808edb4432428df8a67da4bb314fd1f27adc4a05754c1a492091741a7b6875ebd9f6a509cc4c5ad85643fc40395b6e0cadee548b25cc439cc9b725980156"
-- Release signing key (Andreas Bombe), as listed by Arch Linux.
local signing_key = "25714AECDBFDACEE1CE95FE77F6022516E869F64"

-- As Arch Linux builds it: the reproducible mkfs.fat commit Arch applies,
-- the mkdosfs/dosfsck compatibility names, and upstream's test suite.
-- Rocky Linux builds the same release without patches.

metadata({
	name = "dosfstools",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "DOS filesystem utilities",
	website = "https://github.com/dosfstools/dosfstools",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "dosfstools contributors",
		website = "https://github.com/dosfstools/dosfstools",
	},
	-- With the compat links Arch Linux enables (dosfsck, mkfs.vfat, ...).
	bins = {
		"fatlabel",
		"fsck.fat",
		"mkfs.fat",
		"dosfsck",
		"dosfslabel",
		"fsck.msdos",
		"fsck.vfat",
		"mkdosfs",
		"mkfs.msdos",
		"mkfs.vfat",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "dosfsck" },
		hints = { dnf = "dosfstools", pacman = "dosfstools" },
	},
	tags = { "c", "cli", "filesystem", "fat" },
	sources = {
		{
			url = "https://github.com/dosfstools/dosfstools/releases/download/v" .. version .. "/dosfstools-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					-- xxd, which the tests make reference images with
					"zoi:@core/vim",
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

local src = "dosfstools-" .. version

function prepare()
	-- Upstream commit 8da7bc9, which Arch Linux applies: mkfs.fat output
	-- becomes reproducible (SOURCE_DATE_EPOCH for the volume ID and times).
	sh.run([[cd "$SRC" && patch -Np1 -i "$PKGLUADIR/patches/0001-reproducible-mkfs.patch"]], { SRC = src })
end

function build()
	autotools.configure(src, {
		"--libexecdir=/usr/lib",
		"--sbindir=/usr/bin",
		"--mandir=/usr/share/man",
		"--docdir=/usr/share/doc/dosfstools",
		"--enable-compat-symlinks",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite: mkfs.fat against reference images, fsck.fat
	-- on damaged ones, and fatlabel (xxd builds the images). Then the
	-- staged tools make, check, label and check again a FAT32 image.
	autotools.check(src)
	sh.run([[
		b="$ROOT/usr/bin"
		w="$(mktemp -d "$PWD/dosfs-test.XXXXXX")"
		truncate -s 64M "$w/fat.img"
		"$b/mkfs.fat" -F 32 -n ZOITEST "$w/fat.img"
		"$b/fsck.fat" -n "$w/fat.img"
		test "$("$b/fatlabel" "$w/fat.img")" = ZOITEST
		"$b/fatlabel" "$w/fat.img" RELABEL
		test "$("$b/fatlabel" "$w/fat.img")" = RELABEL
		"$b/fsck.fat" -n "$w/fat.img"
		test -L "$b/mkdosfs"
		rm -rf "$w"
	]])
	return true
end
