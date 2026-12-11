local version = ZOI.VERSION or "4.2"
local sha512 = "3cc0808edb4432428df8a67da4bb314fd1f27adc4a05754c1a492091741a7b6875ebd9f6a509cc4c5ad85643fc40395b6e0cadee548b25cc439cc9b725980156"
-- Release signing key (Andreas Bombe), as listed by Arch Linux.
local signing_key = "25714AECDBFDACEE1CE95FE77F6022516E869F64"

metadata({
	name = "dosfstools",
	repo = "core",
	version = version,
	revision = "1",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- Upstream commit 8da7bc9, which Arch Linux applies: mkfs.fat output
	-- becomes reproducible (SOURCE_DATE_EPOCH for the volume ID and times).
	cmd(
		[[
		patch -d "dosfstools-$VER" -Np1 -i "$PKGLUADIR/patches/0001-reproducible-mkfs.patch"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "dosfstools-$VER"
		./configure \
			--prefix=/usr \
			--libexecdir=/usr/lib \
			--sbindir=/usr/bin \
			--mandir=/usr/share/man \
			--docdir=/usr/share/doc/dosfstools \
			--enable-compat-symlinks
		make
	]],
		opts
	)
end

function package()
	cmd([[make -C "dosfstools-$VER" DESTDIR="$ROOT" install]], opts)

	zlicense("dosfstools-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		truncate -s 8M fat.img
		"$ROOT/usr/bin/mkfs.fat" -n ZOITEST fat.img
		"$ROOT/usr/bin/fsck.fat" -n fat.img
		rm fat.img
	]],
		opts
	)
	return true
end
