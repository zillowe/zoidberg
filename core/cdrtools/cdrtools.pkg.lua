local version = ZOI.VERSION or "3.02a09"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge); the hash matches Gentoo's
-- Manifest (sha512) and Arch Linux's PKGBUILD (sha256). Upstream publishes
-- no signature.
local sha512 =
	"59c31186f163c7aaa96083efeb0bc31e697c5d53d3343ec487eddd90dc8df6cfee50a69859a64a7004585c73a081cc453cc647c563b32ef74070d075039342d4"
-- The tarball's directory carries the release series only.
local series = version:match("^(%d+%.%d+)")

-- CD, DVD and Blu-ray recording and ISO 9660 tools (cdrecord, mkisofs,
-- readcd, cdda2wav, isoinfo, ...), as Arch Linux builds them: installed
-- under /usr with rscsi in /usr/bin, without the static libraries, headers
-- and library manual pages, the sg module loaded at boot for cdrecord, and
-- the cdrkit names (wodim, genisoimage, readom, icedax) as links.

metadata({
	name = "cdrtools",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Highly portable CD/DVD/Blu-ray command line recording software",
	website = "https://sourceforge.net/projects/cdrtools/",
	git = "https://codeberg.org/schilytools/schilytools",
	-- As Arch Linux.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later AND CDDL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jörg Schilling",
		website = "https://sourceforge.net/projects/cdrtools/",
	},
	bins = {
		"cdda2wav",
		"cdrecord",
		"genisoimage",
		"icedax",
		"isoinfo",
		"mkisofs",
		"readcd",
		"readom",
		"rscsi",
		"scgcheck",
		"wodim",
	},
	backup = {
		"${usrroot}/etc/default/cdrecord",
		"${usrroot}/etc/default/rscsi",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mkisofs" },
		hints = { pacman = "cdrtools" },
	},
	tags = { "c", "cli", "cd", "dvd", "iso9660", "burning" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/cdrtools/cdrtools-" .. version .. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/47/cdrtools-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl",
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/libcap",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl:libs",
			"zoi:@core/glibc",
			"zoi:@core/libcap",
		},
	},
})

local src = "cdrtools-" .. series

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: /usr instead of /opt/schily, files owned by root,
		-- rscsi in bin.
		sh.run(
			[[
			cd "$SRC"
			sed -i 's|/opt/schily|/usr|g' DEFAULTS/Defaults.linux
			sed -i 's|DEFINSGRP=.*|DEFINSGRP=root|' DEFAULTS/Defaults.linux
			sed -i 's|INSDIR=\s*sbin|INSDIR=bin|' rscsi/Makefile
		]],
			{ SRC = src }
		)
	end)
end

-- Schily's makefiles build serially (Arch Linux: !makeflags); the old C
-- needs gnu89.
local make_env = [[
	export GMAKE_NOWARN=true
	export CFLAGS="${CFLAGS:-} -std=gnu89 -fno-strict-aliasing"
	unset MAKEFLAGS
]]

function build()
	once.run("built", function()
		sh.run(
			make_env .. [[
			make -C "$SRC" INS_BASE=/usr INS_RBASE=/ VERSION_OS="_Parlex" LDOPTX="${LDFLAGS:-}"
		]],
			{ SRC = src }
		)
	end)
end

function package()
	sh.run(
		make_env .. [[
		make -C "$SRC" INS_BASE=/usr INS_RBASE=/ DESTDIR="$ROOT" install

		# As Arch Linux: no static libraries, headers or library manual
		# pages (those of libschily conflict with other packages).
		rm "$ROOT"/usr/lib/*.a
		rm -r "$ROOT/usr/lib/profiled" "$ROOT/usr/include" "$ROOT/usr/share/man/man3"

		# cdrecord needs the SCSI generic driver.
		echo sg | install -Dm644 /dev/stdin "$ROOT/usr/lib/modules-load.d/cdrecord.conf"

		# Installed as --x--x--x (and cdrecord setuid in some setups).
		chmod a+rx "$ROOT"/usr/bin/*

		# The cdrkit names, as Arch Linux.
		ln -s cdrecord "$ROOT/usr/bin/wodim"
		ln -s readcd "$ROOT/usr/bin/readom"
		ln -s mkisofs "$ROOT/usr/bin/genisoimage"
		ln -s cdda2wav "$ROOT/usr/bin/icedax"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/CDDL.Schily.txt")
	zlicense(src .. "/GPL-2.0.txt")
	zlicense(src .. "/LGPL-2.1.txt")
end

function test()
	-- Upstream's tests (as Arch Linux runs them); then the staged mkisofs
	-- makes an ISO image with Rock Ridge and Joliet, which isoinfo lists.
	sh.run(
		make_env .. [[
		make -C "$SRC" tests
		"$ROOT/usr/bin/cdrecord" -version | grep -F "$SERIES"
		w="$(mktemp -d "$PWD/cdrtools-test.XXXXXX")"
		mkdir "$w/tree"
		echo zoi > "$w/tree/hello.txt"
		"$ROOT/usr/bin/mkisofs" -quiet -R -J -V ZOITEST -o "$w/test.iso" "$w/tree"
		"$ROOT/usr/bin/isoinfo" -d -i "$w/test.iso" | grep -q 'Volume id: ZOITEST'
		"$ROOT/usr/bin/isoinfo" -R -l -i "$w/test.iso" | grep -q 'hello.txt'
		"$ROOT/usr/bin/isoinfo" -R -i "$w/test.iso" -x /hello.txt | grep -qx zoi
		rm -rf "$w"
	]],
		{ SRC = src, SERIES = series }
	)
	return true
end
