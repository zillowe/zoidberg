local version = ZOI.VERSION or "1.0.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest (Arch Linux lists the same
-- SourceForge tarball). Upstream publishes no signature.
local sha512 =
	"19887a6f452fa7da8924901ad841f5c4a434a3bde56c932ddb43717592aa744281e3a8ad220231e11d7e6bc3b0e704952a8324e5f85d4e088675edceeeca7dc8"

-- As Arch Linux builds it: the build system regenerated, without the GTK
-- player (playdv), and without SDL (not packaged). main has libdv and the
-- dubdv, dvconnect and encodedv tools; dev the headers, .so link and
-- pkg-config file.

metadata({
	name = "libdv",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Software codec for DV video (IEC 61834, SMPTE 314M)",
	website = "https://libdv.sourceforge.net/",
	git = "https://sourceforge.net/projects/libdv/",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Charles 'Buck' Krasic, Erik Walthinsen and the libdv developers",
		website = "https://libdv.sourceforge.net/",
	},
	-- main: libdv.so.4, dubdv, dvconnect and encodedv
	-- dev: the headers, libdv.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dubdv", "dvconnect", "encodedv" },
		dev = {},
	},
	sub_provides = {
		main = { "libdv.so" },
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
			libs = { "libdv.so.4" },
			hints = { dnf = "libdv", pacman = "libdv", apt = "libdv4t64" },
		},
	},
	tags = {
		"c",
		"library",
		"video",
		"codec",
	},
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/libdv/libdv-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/57/libdv-" .. version .. ".tar.gz",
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/popt",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/popt",
				},
			},
			dev = {
				required = {
					"zoi:@main/libdv",
				},
			},
		},
	},
})

local src = "libdv-" .. version
local dev_files = { "usr/include", "usr/lib/libdv.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		-- configure.ac uses SDL 1's macro, which autoconf needs to know even
		-- though SDL is off.
		sh.run(
			[[
			cd "$SRC"
			echo 'AC_DEFUN([AM_PATH_SDL], [:])' > acinclude.m4
			# encodedv and dubdv free popt's context before they use the
			# file names from it, which popt 1.19 and later free with it:
			# they would open a garbage name and write nothing.
			for f in encodedv/encodedv.c encodedv/insert_audio.c; do
				sed -i '/^\tpoptFreeContext(optCon);$/d' "$f"
				if grep -q poptFreeContext "$f"; then exit 1; fi
			done
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-gtk",
			"--disable-sdl",
			"--disable-static",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's checks, then encodedv turning generated PPM frames
		-- into a DV stream.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libdv.so.4"
			for i in 0 1 2; do
				{ printf 'P6\n720 576\n255\n'; head -c 1244160 /dev/urandom; } > "f$i.ppm"
			done
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/encodedv" f%d.ppm 0 2 > t.dv
			test -s t.dv
			rm f0.ppm f1.ppm f2.ppm t.dv
		]],
		dev = [[
			test -f "$ROOT/usr/include/libdv/dv.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libdv)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
