local version = ZOI.VERSION or "1.7.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (SHA512; Arch Linux is on 1.7.2). Upstream signs nothing.
local sha512 =
	"00485b662d49a5ff485094cd278a5d037d8ae18c5a9f537a361637e6cc072ff37eba9bae4ca0877edc1d39e9119513fa1833ed1ee11abb03128f3d587b6ccd5a"

-- Movit, the modern video toolkit (high-quality, GPU-accelerated video
-- filters on OpenGL shaders), as Arch Linux builds it: libmovit with
-- Eigen, FFTW and libepoxy, built with C++17 and serially (upstream's
-- Makefile races). MLT's opengl module (@main/mlt) uses it. Upstream's
-- tests render through OpenGL (Arch Linux runs them under Xvfb with
-- llvmpipe, skipping ten precision-bound ones); they are not run here:
-- test() checks the staged library, which has the shaders compiled in
-- (since 1.7; none are installed). The tarball ships no license text; the
-- README states the license (GPL-2.0-or-later, as every source file's
-- header).
--   main: libmovit
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "movit",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The modern video toolkit",
	website = "https://movit.sesse.net/",
	git = "https://git.sesse.net/?p=movit",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steinar H. Gunderson",
		website = "https://movit.sesse.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libmovit.so" },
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
			libs = { "libmovit.so.8" },
			hints = { dnf = "movit", pacman = "movit", apt = "libmovit8" },
		},
	},
	tags = { "c++", "library", "video", "opengl", "gpu" },
	sources = {
		{
			url = "https://movit.sesse.net/movit-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fftw:dev",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					-- epoxy.pc requires x11
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/eigen",
					"zoi:@main/libepoxy",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fftw:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/libepoxy",
				},
			},
			dev = {
				required = {
					"zoi:@core/fftw:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@main/eigen",
					"zoi:@main/libepoxy",
					"zoi:@main/movit",
				},
			},
		},
	},
})

local src = "movit-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libmovit.so",
	"usr/lib/pkgconfig",
}

function build()
	-- configure requires SDL 3, which only the tests and the demo use:
	-- setting its flags skips the check, and only the library is built.
	sh.run(
		[[
		cd "$SRC"
		SDL3_CFLAGS=" " SDL3_LIBS=" " CXXFLAGS="$CXXFLAGS --std=c++17" ./configure --prefix=/usr
	]],
		{ SRC = src }
	)
	-- As Arch Linux: serially.
	sh.run([[make -C "$SRC" -j1 libmovit.la]], { SRC = src })
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete; rm -f "$ROOT"/usr/lib/*.a]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end
	zlicense(src .. "/README")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libmovit.so.8"
			for lib in libepoxy libfftw3; do
				readelf -d "$ROOT/usr/lib/libmovit.so.8" | grep -q "$lib"
			done
			grep -q 'header\.130\.frag' "$ROOT/usr/lib/libmovit.so.8"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/movit/effect_chain.h"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists movit
			test -L "$ROOT/usr/lib/libmovit.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
