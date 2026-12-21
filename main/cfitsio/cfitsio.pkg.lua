local version = ZOI.VERSION or "4.7.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- NASA HEASARC's release tarball; the hash matches Fedora's sources file
-- (SHA512) and Alpine Linux's APKBUILD. 4.7.0 is the newest release with a
-- published hash of the tarball (Arch Linux builds the 4.8.0 git tag).
-- Upstream signs nothing.
local sha512 =
	"cc6ac5218fbe5c71ba6ae3fec7dd239af47aff4301611980db7c926cefa64a3d8bce2422162ef49d3fcaf25e94c5a695b3bf2a8aa2cf70001842649150756bea"

-- CFITSIO, NASA's library for the FITS astronomical data format, as Arch
-- Linux builds it: thread-safe (pthreads), remote files through curl, the
-- helper programs (fpack, funpack, fitscopy, fitsverify, and imcopy, smem
-- and speed renamed with a cfitsio- prefix as Arch Linux does, their
-- names being generic) and no test programs. Gwenview's FITS support uses
-- it. test() checks the staged files.
--   main: the library and programs
--   dev:  the headers, .so link, CMake package and pkg-config file

metadata({
	name = "cfitsio",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library of C and Fortran subroutines for reading and writing data files in FITS (Flexible Image Transport System) data format",
	website = "https://heasarc.gsfc.nasa.gov/fitsio/",
	git = "https://github.com/HEASARC/cfitsio",
	license = "CFITSIO",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NASA HEASARC",
		website = "https://heasarc.gsfc.nasa.gov/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fpack", "funpack", "fitscopy", "fitsverify", "cfitsio-imcopy", "cfitsio-smem", "cfitsio-speed" },
		dev = {},
	},
	sub_provides = {
		main = { "libcfitsio.so" },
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
			libs = { "libcfitsio.so.10" },
			hints = { dnf = "cfitsio", pacman = "cfitsio", apt = "libcfitsio10t64" },
		},
	},
	tags = { "c", "library", "fits", "astronomy", "science" },
	sources = {
		{
			url = "https://heasarc.gsfc.nasa.gov/FTP/software/fitsio/c/cfitsio-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/zlib",
					"zoi:@main/cfitsio",
				},
			},
		},
	},
})

local src = "cfitsio-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libcfitsio.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DUSE_PTHREADS=ON",
			"-DTESTS=OFF",
			"-DUTILS=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- Generic program names get a cfitsio- prefix, as Arch Linux does.
	sh.run([[
		for b in imcopy smem speed; do
			mv "$ROOT/usr/bin/$b" "$ROOT/usr/bin/cfitsio-$b"
		done
	]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/licenses/License.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libcfitsio.so.10"
			readelf -d "$ROOT/usr/lib/libcfitsio.so.10" | grep -q 'libcurl'
			nm -D --defined-only "$ROOT/usr/lib/libcfitsio.so.10" | grep -q ' ffopen$'
			test -x "$ROOT/usr/bin/fpack"
			test -x "$ROOT/usr/bin/fitsverify"
			test -x "$ROOT/usr/bin/cfitsio-imcopy"
			test ! -e "$ROOT/usr/bin/imcopy"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/fitsio.h"
			test -L "$ROOT/usr/lib/libcfitsio.so"
			grep -q "$VER" "$ROOT/usr/lib/cmake/cfitsio/cfitsioConfigVersion.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion cfitsio)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
