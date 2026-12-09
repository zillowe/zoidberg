local version = ZOI.VERSION or "3.8"
-- The hash matches Gentoo's Manifest (sys-block/parted).
local sha512 = "b1f669bfce41cfe1ce3678d19ee7c78db4c4b8ffccf02491b30289a52983be44aeb4f3a3f541817472fb7dede657d1d523393a29384835fbc25cdf7c2eba6dc2"
-- Release signing key (Brian C. Lane), one of those Arch Linux lists.
local signing_key = "872F3A8A0B84905AFFBC8766FF9868A2D488A5A9"

metadata({
	name = "parted",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A program for creating, destroying, resizing, checking and copying partitions",
	website = "https://www.gnu.org/software/parted/",
	git = "https://git.savannah.gnu.org/git/parted.git",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNU Parted developers",
		website = "https://www.gnu.org/software/parted/",
	},
	bins = { "parted", "partprobe" },
	provides = { "libparted.so", "libparted-fs-resize.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libparted.so.2" },
		hints = { dnf = "parted", pacman = "parted" },
	},
	tags = { "c", "cli", "partitioning", "disk" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/device-mapper",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/device-mapper",
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
			"zoi:@core/readline",
			"zoi:@core/util-linux:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "parted-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://ftpmirror.gnu.org/gnu/parted" \
				"https://ftp.gnu.org/gnu/parted" \
				"https://mirrors.kernel.org/gnu/parted"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "parted-$VER.tar.xz"
		fetch "parted-$VER.tar.xz.sig"
		echo "$SHA512  parted-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "parted-$VER.tar.xz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (without --disable-debug, which
	-- fatresize needs).
	cmd(
		[[
		cd "parted-$VER"
		./configure \
			--prefix=/usr \
			--sbindir=/usr/bin \
			--disable-rpath \
			--disable-static
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "parted-$VER" DESTDIR="$ROOT" install
		# Libtool archives are not shipped (as with Arch's !libtool).
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -f "$ROOT/usr/share/info/dir"
	]],
		opts
	)

	zlicense("parted-" .. version .. "/COPYING")
end

function test()
	-- Upstream's test suite mostly needs root and loop devices; this
	-- partitions a disk image file instead.
	cmd(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/parted" --version
		truncate -s 64M parted-test.img
		"$ROOT/usr/bin/parted" -s parted-test.img mklabel gpt \
			mkpart ESP fat32 1MiB 33MiB set 1 esp on mkpart root ext4 33MiB 100%
		"$ROOT/usr/bin/parted" -s -m parted-test.img unit MiB print | grep -q '^2:33'
		rm -f parted-test.img
	]],
		opts
	)
	return true
end
