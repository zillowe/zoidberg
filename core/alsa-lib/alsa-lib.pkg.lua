local version = ZOI.VERSION or "1.2.16.1"
-- Matches Arch Linux's sha512sums for the same tarball.
local sha512 =
	"2ddc5eef7fafe73ba6d8e4f79640a5aaa6e27aac2c77075fda9ee8ae61727bddfcda661e257057d8cf2f1647897d33153703f9ba913574ae7f1fbec53db3fa22"
-- ALSA Release Team (Package Signing Key v1), published by upstream as
-- https://www.alsa-project.org/files/pub/gpg-release-key-v1.txt and listed
-- by Arch Linux.
local signing_key = "F04DF50737AC1A884C4B3D718380596DA6E59C91"

metadata({
	name = "alsa-lib",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An alternative implementation of Linux sound support",
	website = "https://www.alsa-project.org/",
	git = "https://github.com/alsa-project/alsa-lib",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The ALSA project",
		website = "https://www.alsa-project.org/",
	},
	bins = { "aserver" },
	provides = { "libasound.so", "libatopology.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libasound.so.2", "libatopology.so.2" },
		hints = { dnf = "alsa-lib", pacman = "alsa-lib" },
	},
	tags = { "c", "library", "audio", "alsa", "sound" },
	sources = {
		{
			url = "https://www.alsa-project.org/files/pub/lib/alsa-lib-" .. version .. ".tar.bz2",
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
					-- pkg-config, for the check in test().
					"zoi:@core/pkgconf",
					"zoi:@core/sed",
				},
			},
		},
	},
	runtime = {
		-- As Arch Linux: the UCM and topology configurations are read at
		-- run time (alsactl init, for one, sets cards up from UCM).
		required = {
			"zoi:@core/alsa-topology-conf",
			"zoi:@core/alsa-ucm-conf",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Options follow Arch Linux's PKGBUILD, without its autoreconf (the
	-- release tarball ships configure) and without the Python mixer
	-- modules. LTO needs -flto-partition=none
	-- (https://github.com/alsa-project/alsa-lib/issues/110), added only
	-- when the build flags turn LTO on, so configure's default flags stay
	-- otherwise.
	cmd(
		[[
		case " ${CFLAGS:-} " in
			*" -flto"*) export CFLAGS="$CFLAGS -flto-partition=none" ;;
		esac
		cd "alsa-lib-$VER"
		./configure \
			--prefix=/usr \
			--without-debug \
			--disable-python
		# As Arch Linux: prevent excessive overlinking due to libtool.
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "alsa-lib-$VER" DESTDIR="$ROOT" install
	]],
		opts
	)

	local src = "alsa-lib-" .. version
	zdoc(src .. "/MEMORY-LEAK")
	zdoc(src .. "/TODO")
	zdoc(src .. "/NOTES")
	zdoc(src .. "/ChangeLog")
	zdoc(src .. "/doc/asoundrc.txt")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite (as Arch Linux's check()), then the staged
	-- library and its pkg-config file.
	cmd(
		[[
		LD_LIBRARY_PATH="$PWD/alsa-lib-$VER/src/.libs" \
			make -C "alsa-lib-$VER" check
		test -e "$ROOT/usr/lib/libasound.so.2"
		test -e "$ROOT/usr/lib/libatopology.so.2"
		test -f "$ROOT/usr/share/alsa/alsa.conf"
		pkg-config --exists --print-errors \
			--with-path="$ROOT/usr/lib/pkgconfig" alsa
	]],
		opts
	)
	return true
end
