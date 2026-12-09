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
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/texinfo",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "mtools-" .. version .. ".tar.bz2"
	cmd(
		[[
		fetch() {
			for base in \
				"https://ftpmirror.gnu.org/gnu/mtools" \
				"https://mirrors.kernel.org/gnu/mtools" \
				"https://ftp.gnu.org/gnu/mtools"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "mtools-$VER.tar.bz2"
		fetch "mtools-$VER.tar.bz2.sig"
		echo "$SHA512  mtools-$VER.tar.bz2" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd(
		[[
		tar -xf "mtools-$VER.tar.bz2"
		# comment entry in default config
		sed -e '/^SAMPLE FILE$/s:^:# :' -i "mtools-$VER/mtools.conf"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, except that floppyd (the remote
	-- floppy daemon) is not built: it needs libX11 and libXau, which
	-- Zoidberg does not package, so libx11 is not a build dependency.
	cmd(
		[[
		cd "mtools-$VER"
		./configure \
			--prefix=/usr \
			--mandir=/usr/share/man \
			--infodir=/usr/share/info \
			--sysconfdir=/etc \
			--without-x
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
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/mtools" --version
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/mformat" --version
	]],
		{ check = true }
	)
	return true
end
