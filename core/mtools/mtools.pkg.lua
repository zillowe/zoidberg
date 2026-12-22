local version = ZOI.VERSION or "4.0.50"
local sha512 = "4c895b4d9d84d885c1dbcaf394712ed063298347f60fb5abe0fe518918eae5ca17397850c3b600dcc6df130c19fe3e83a16aa57d49dadf1e5c33f51429837d8d"
-- Release signing key (Alain Knaff), listed as a valid key by Arch Linux.
local signing_key = "51A23D9D7C4DF41AA48FA893E99CF5537790B839"

metadata({
	name = "mtools",
	repo = "core",
	-- Moved from extra: the Limine bootloader needs it to build.
	replaces = { "@extra/mtools<=4.0.50" },
	version = version,
	-- As in Arch Linux, whose earlier mtools versions had a larger number.
	epoch = 1,
	revision = "2",
	debug = { sub_package = true },
	description = "A collection of utilities to access MS-DOS disks",
	website = "https://www.gnu.org/software/mtools/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alain Knaff",
		website = "https://www.gnu.org/software/mtools/",
	},
	bins = {
		"amuFormat.sh",
		"floppyd",
		"floppyd_installtest",
		"lz",
		"mattrib",
		"mbadblocks",
		"mcat",
		"mcd",
		"mcheck",
		"mcomp",
		"mcopy",
		"mdel",
		"mdeltree",
		"mdir",
		"mdoctorfat",
		"mdu",
		"mformat",
		"minfo",
		"mkmanifest",
		"mlabel",
		"mmd",
		"mmount",
		"mmove",
		"mpartition",
		"mrd",
		"mren",
		"mshortname",
		"mshowfat",
		"mtools",
		"mtoolstest",
		"mtype",
		"mxtar",
		"mzip",
		"tgz",
		"uz",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mtools" },
		hints = { dnf = "mtools", pacman = "mtools" },
	},
	backup = {
		"${usrroot}/etc/mtools.conf",
	},
	tags = { "c", "cli", "filesystem", "fat" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/mtools/mtools-" .. version .. ".tar.bz2",
				"https://mirrors.kernel.org/gnu/mtools/mtools-" .. version .. ".tar.bz2",
				"https://ftp.gnu.org/gnu/mtools/mtools-" .. version .. ".tar.bz2",
			},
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
					"zoi:@core/texinfo",
					-- floppyd
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxau:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
		},
		-- As Arch Linux: only floppyd links them.
		optional = {
			"zoi:@core/xorg/libx11: required by floppyd",
			"zoi:@core/xorg/libxau: required by floppyd",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		# comment entry in default config
		sed -e '/^SAMPLE FILE$/s:^:# :' -i "mtools-$VER/mtools.conf"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, with floppyd (the remote floppy
	-- daemon, which links libX11 and libXau), named explicitly.
	cmd(
		[[
		cd "mtools-$VER"
		./configure \
			--prefix=/usr \
			--mandir=/usr/share/man \
			--infodir=/usr/share/info \
			--sysconfdir=/etc \
			--with-x
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "mtools-$VER" DESTDIR="$ROOT" install
		install -vDm644 "mtools-$VER/mtools.conf" -t "$ROOT/etc/"
	]],
		opts
	)

	local src = "mtools-" .. version
	zdoc(src .. "/README")
	zdoc(src .. "/NEWS")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream ships no self-tests. With the shipped mtools.conf (whose
	-- sample line prepare() comments out, or every command would reject
	-- it), the staged tools format a FAT image, copy a file into it, list
	-- it and read it back.
	cmd(
		[[
		export MTOOLSRC="$ROOT/etc/mtools.conf"
		B="$ROOT/usr/bin"
		"$B/mtools" --version | grep -qF "$VER"
		readelf -d "$B/floppyd" | grep -q 'NEEDED.*libX11'
		w="$(mktemp -d "$PWD/mtools-test.XXXXXX")"
		printf 'Zoidberg was here.\n' > "$w/zoi.txt"
		"$B/mformat" -i "$w/fat.img" -C -f 1440 -v ZOITEST ::
		"$B/mcopy" -i "$w/fat.img" "$w/zoi.txt" ::/ZOI.TXT
		"$B/mdir" -i "$w/fat.img" ::/ | grep -q 'ZOI *TXT'
		"$B/mlabel" -i "$w/fat.img" -s :: | grep -qF ZOITEST
		test "$("$B/mtype" -i "$w/fat.img" ::/ZOI.TXT)" = 'Zoidberg was here.'
		rm -rf "$w"
	]],
		opts
	)
	return true
end
