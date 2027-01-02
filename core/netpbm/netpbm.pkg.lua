local version = ZOI.VERSION or "10.86.52"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Netpbm releases are not signed. This is the super_stable release tarball,
-- hashed from a download.
local sha256 = "71a7a72ff121327d4de4dea96c6b20a8a6f784aee1d235eb71eb2d16cdbbf65a"

-- As Arch Linux builds it: the super_stable series of the Netpbm image
-- toolkit (the pnm/pbm/pgm/ppm/pam converters and filters groff's
-- pre-grohtml and gts' happrox use) and libnetpbm, with TIFF, JPEG, PNG,
-- zlib, JBIG and libxml2 (svgtopam), and Arch's security patches
-- (patches/: CAN-2005-2471 in pstopnm, and Fedora's code and script
-- hardening, without its checks in ximtoppm and for the comments in
-- rle_getrow, where upstream checks the sizes itself), and one of our own:
-- rletopnm wrote a byte past the end of a comment without its NUL.
-- Differences from Arch: JBIG-KIT is linked as the shared
-- library @core/jbigkit builds (Arch links its static one), and there are
-- no manual pages or HTML user guide: Arch generates both from the user
-- guide in upstream's Subversion repository, which has no release archive
-- or published hash (`man` points to the online guide, NETPBM_DOCURL).
-- Split as Rocky Linux: main has the programs, libnetpbm and its data,
-- dev the headers and .so link.

metadata({
	name = "netpbm",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A toolkit for manipulation of graphic images",
	website = "https://netpbm.sourceforge.net/",
	git = "https://svn.code.sf.net/p/netpbm/code",
	license = "Artistic-1.0 AND GPL-2.0-only AND LGPL-2.0-only AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Bryan Henderson and the Netpbm contributors",
		website = "https://netpbm.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "anytopnm", "pamcut", "pamscale", "pbmmake", "pngtopam", "pnmcrop", "pnmtopng", "pnmtops" },
		dev = {},
	},
	sub_provides = {
		main = { "libnetpbm.so" },
		dev = {},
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
			commands = { "pnmtops" },
			libs = { "libnetpbm.so.10" },
			hints = { dnf = "netpbm-progs", pacman = "netpbm", apt = "netpbm" },
		},
		dev = {
			hints = { dnf = "netpbm-devel", pacman = "netpbm", apt = "libnetpbm-dev" },
		},
	},
	tags = { "c", "cli", "library", "graphics", "image" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/netpbm/super_stable/"
				.. version
				.. "/netpbm-"
				.. version
				.. ".tgz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/jbigkit:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/jbigkit",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libxml2",
					"zoi:@core/perl",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/netpbm",
				},
			},
		},
	},
})

local src = "netpbm-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in netpbm-CAN-2005-2471.patch netpbm-security-code.patch netpbm-security-scripts.patch \
				netpbm-rle-comment-heap.patch; do
				patch -Np1 -i "$PKGLUADIR/patches/$p"
			done
			# Arch Linux's configuration, without the interactive configure.
			cp config.mk.in config.mk
			cat >> config.mk <<'EOF'
CFLAGS_SHLIB = -fPIC
NETPBM_DOCURL = https://netpbm.sourceforge.net/doc/
TIFFLIB = libtiff.so
JPEGLIB = libjpeg.so
PNGLIB = libpng.so
ZLIB = libz.so
JBIGLIB = libjbig.so
EOF
			sed -i 's|misc|share/netpbm|' common.mk
			sed -e 's|/sharedlink|/lib|' -e 's|/staticlink|/lib|' -i lib/Makefile
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- As Arch Linux: the C dialect the old sources expect.
		sh.run([[make -C "$SRC" CFLAGS="${CFLAGS:--O2} -std=gnu17"]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		cd "$SRC"
		make pkgdir="$ROOT/usr" PKGMANDIR=share/man install-run install-dev
		rm -f "$ROOT"/usr/lib/libnetpbm.a
		# As Arch Linux: the obsolete pgmtopbm as a wrapper.
		printf '#!/bin/sh\npamditherbw "$@" | pamtopnm\n' > "$ROOT/usr/bin/pgmtopbm"
		chmod 755 "$ROOT/usr/bin/pgmtopbm"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove({ "usr/include", "usr/lib/libnetpbm.so" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libnetpbm.so" })
	end

	zlicense(src .. "/doc/copyright_summary")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A round trip through PNG and PostScript, as groff's tools use
		-- them.
		main = [[
			export PATH="$ROOT/usr/bin:$PATH" LD_LIBRARY_PATH="$ROOT/usr/lib"
			t="$(mktemp -d)"
			pbmmake -white 16 8 > "$t/a.pbm"
			pnmtopng "$t/a.pbm" > "$t/a.png"
			pngtopam "$t/a.png" | pamfile | grep -q '16 by 8'
			pnmtops -noturn "$t/a.pbm" | head -1 | grep -q '^%!PS'
			pamcut -width 4 "$t/a.pbm" | pamfile | grep -q '4 by 8'
			test -x "$ROOT/usr/bin/pgmtopbm"
			rm -r "$t"
		]],
		dev = [[
			test -f "$ROOT/usr/include/netpbm/pam.h"
			test -L "$ROOT/usr/lib/libnetpbm.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
