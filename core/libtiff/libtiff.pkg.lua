local version = ZOI.VERSION or "4.7.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's APKBUILD and Fedora's sources file (sha512) for
-- upstream's release tarball. Its signature (.sig, by Even Rouault, whom
-- Arch Linux lists for the signed git tag) is not checked: that key is
-- bound only with SHA-1 self-signatures, which Zoi's policy rejects.
local sha512 =
	"bad66954a7e7e158c6dcbfc0e2d0032b8f3e2a354b6d0fdbb8038a7963e36c5b8a433dd4ee81c6c4dabfb50094152d440aa1f32b5299098c9ae29e55de2e41fc"

-- As Arch Linux builds it (CMake; JBIG, libdeflate, JPEG, WebP, LZMA,
-- zlib and Zstandard codecs, the C++ library and tiffgt, the OpenGL viewer,
-- with main/freeglut). The documentation is built with Sphinx (its built-in
-- sphinxdoc theme): manual pages and the HTML manual. LERC is off, as Arch
-- Linux has no lerc either. core because @core/lcms2 links it.
-- Split as Fedora splits it: main (libtiff and libtiffxx), dev (headers,
-- .so links, pkg-config and CMake files, API manual pages) and tools
-- (tiffinfo, tiffcp and the other command-line programs), plus tiffgt (the
-- viewer, so the tools need no OpenGL; Arch Linux makes freeglut optional
-- for it) and docs (the HTML manual).

metadata({
	name = "libtiff",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Library for manipulation of TIFF images",
	website = "https://libtiff.gitlab.io/libtiff/",
	git = "https://gitlab.com/libtiff/libtiff",
	license = "libtiff",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sam Leffler, Silicon Graphics and the LibTIFF contributors",
		website = "https://libtiff.gitlab.io/libtiff/",
	},
	sub_packages = { "main", "dev", "tools", "tiffgt", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = {
			"fax2ps",
			"fax2tiff",
			"pal2rgb",
			"ppm2tiff",
			"raw2tiff",
			"tiff2bw",
			"tiff2pdf",
			"tiff2ps",
			"tiff2rgba",
			"tiffcmp",
			"tiffcp",
			"tiffcrop",
			"tiffdither",
			"tiffdump",
			"tiffinfo",
			"tiffmedian",
			"tiffset",
			"tiffsplit",
		},
		tiffgt = { "tiffgt" },
		docs = {},
	},
	sub_provides = {
		main = { "libtiff.so", "libtiffxx.so" },
		dev = {},
		tools = {},
		tiffgt = {},
		docs = {},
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
			libs = { "libtiff.so.6", "libtiffxx.so.6" },
			hints = { dnf = "libtiff", pacman = "libtiff", apt = "libtiff6" },
		},
		tools = {
			commands = { "tiffinfo", "tiffcp" },
			hints = { dnf = "libtiff-tools", pacman = "libtiff", apt = "libtiff-tools" },
		},
	},
	tags = { "c", "library", "image", "tiff" },
	sources = {
		{
			url = "https://download.osgeo.org/libtiff/tiff-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/jbigkit:dev",
					"zoi:@core/libdeflate",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libwebp:dev",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- the manual pages and HTML manual
					"zoi:@core/python/sphinx",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					-- tiffgt
					"zoi:@main/freeglut",
					"zoi:@main/glu",
					"zoi:@main/libglvnd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/jbigkit",
					"zoi:@core/libdeflate",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libwebp",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			dev = {
				required = {
					"zoi:@core/libdeflate",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtiff",
					-- libtiff-4.pc names the libraries' .pc files.
					"zoi:@core/libwebp:dev",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			tools = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libtiff",
				},
			},
			tiffgt = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libtiff",
					"zoi:@main/freeglut",
					"zoi:@main/libglvnd",
				},
			},
			docs = {},
		},
	},
})

local src = "tiff-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libtiff.so",
	"usr/lib/libtiffxx.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
	"usr/share/man/man3",
}
local tiffgt_files = { "usr/bin/tiffgt", "usr/share/man/man1/tiffgt.1*" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
			"-Dtiff-opengl=ON",
			"-Dtiff-docs=ON",
			"-Dtiff-contrib=OFF",
			"-Dlerc=OFF",
			"-Djbig=ON",
			"-Dlibdeflate=ON",
			"-Djpeg=ON",
			"-Dlzma=ON",
			"-Dwebp=ON",
			"-Dzlib=ON",
			"-Dzstd=ON",
			"-Dcxx=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		sh.run([[rm -rf "$ROOT/usr/bin" "$ROOT/usr/share/man" "$ROOT/usr/share/doc"]])
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "tools" then
		files.keep({ "usr/bin", "usr/share/man/man1" })
		files.remove(tiffgt_files)
	elseif sub == "tiffgt" then
		files.keep(tiffgt_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the staged library.
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/libtiff.so.6"
			test -e "$ROOT/usr/lib/libtiffxx.so.6"
			for lib in libjbig libdeflate libjpeg libwebp liblzma libzstd; do
				readelf -d "$ROOT/usr/lib/libtiff.so.6" | grep -q "$lib"
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/tiffio.h"
			ls "$ROOT"/usr/share/man/man3/TIFFOpen.3* >/dev/null
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libtiff-4)" = "$VER"
		]],
		-- tiffcp writes a compressed copy of one of upstream's test images,
		-- which tiffinfo reads back.
		tools = [[
			export LD_LIBRARY_PATH="$PWD/build/libtiff"
			"$ROOT/usr/bin/tiffcp" -c zstd "$SRC/test/images/rgb-3c-8b.tiff" tiff-test.tif
			"$ROOT/usr/bin/tiffinfo" tiff-test.tif | grep -q 'Compression Scheme: ZSTD'
			ls "$ROOT"/usr/share/man/man1/tiffcp.1* >/dev/null
			test ! -e "$ROOT/usr/bin/tiffgt"
		]],
		-- The viewer needs a display: check that it is linked with GLUT.
		tiffgt = [[
			test -x "$ROOT/usr/bin/tiffgt"
			readelf -d "$ROOT/usr/bin/tiffgt" | grep -q 'libglut'
		]],
		docs = [[
			test -f "$ROOT/usr/share/doc/tiff/manual/html/index.html"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
