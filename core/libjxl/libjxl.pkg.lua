local version = ZOI.VERSION or "0.13.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hashes match Alpine Linux's APKBUILD (sha512): GitHub's archive of
-- the tag and of the test-data commit it uses. Upstream publishes no
-- signature. Arch Linux has 0.13.0 from git, with no published tarball
-- hash.
local sha512 =
	"f5a6cc4c875c9cdd217001096d34e5912afffdf3a58bae816c1c28c7e241eb0909ea37af0bef6d4b2fb8fae20ae94e29b2ef30fb65f778d4a7d62e07e20e3f85"
local testdata_commit = "73695d303670c90e4d506ea89d9901b081385089"
local testdata_sha512 =
	"8c02a1b7752da9ec93c228436c4bbcdafb5b655e6386a76cf9ccfc4b1c5d4614d9ec3b9931281a57a5348720d4641ff518cb6ed9e06a5dcb0725fd9fda138618"

-- As Arch Linux builds it (CMake, NDEBUG, the system Brotli, Highway and
-- GoogleTest; no benchmark, examples, fuzzers, OpenEXR, viewers or
-- plugins), with upstream's tests and the cjxl/djxl manual pages
-- (asciidoc). The release archive has no git submodules, so, as Alpine
-- Linux, the system Little CMS stands in for skcms and the sjpeg encoder is
-- off. The Doxygen API reference is built (with Graphviz, as Arch Linux's
-- libjxl-doc). Not built: the Java bindings. Split:
--   main:  libjxl, libjxl_cms and libjxl_threads
--   dev:   the headers, .so links and pkg-config files
--   tools: cjxl, djxl, jxlinfo, jxltran and their manual pages
--   docs:  the HTML API reference (Arch's libjxl-doc)
-- Bootstrap note: graphviz's runtime closure reaches this package (through
-- FFmpeg), so the first build of the docs needs a published libjxl, as
-- @core/dav1d's docs do.
-- core/ffmpeg links it (--enable-libjxl).
--
-- OpenEXR (@main/openexr, EXR input and output in cjxl/djxl) and the
-- plugins (the gdk-pixbuf loader with @main/gdk-pixbuf2, the GIMP plugin
-- and the MIME data) stay off because Arch Linux turns them off, not for
-- want of the libraries. gdk-pixbuf2 reads JPEG XL through @main/glycin's
-- jxl loader, which links this package. A loader here would also close a
-- build cycle (gdk-pixbuf2 -> glycin -> libjxl -> gdk-pixbuf2): the very
-- first build would then need libjxl with -DJPEGXL_ENABLE_PLUGINS=OFF,
-- then glycin (bootstrapped as @main/glycin says) and gdk-pixbuf2, then
-- libjxl again.

metadata({
	name = "libjxl",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "JPEG XL image format reference implementation",
	website = "https://jpeg.org/jpegxl/",
	git = "https://github.com/libjxl/libjxl",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The JPEG XL project authors",
		website = "https://github.com/libjxl/libjxl",
	},
	sub_packages = { "main", "dev", "tools", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "cjxl", "djxl", "jxlinfo", "jxltran" },
		docs = {},
	},
	sub_provides = {
		main = { "libjxl.so", "libjxl_cms.so", "libjxl_threads.so" },
		dev = {},
		tools = {},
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
			libs = { "libjxl.so.0.12", "libjxl_threads.so.0.12" },
			hints = { dnf = "libjxl", pacman = "libjxl", apt = "libjxl0.12" },
		},
		tools = {
			commands = { "cjxl", "djxl" },
			hints = { dnf = "libjxl-utils", pacman = "libjxl", apt = "libjxl-tools" },
		},
	},
	tags = { "c++", "library", "cli", "graphics", "image", "jpegxl" },
	sources = {
		{
			url = "https://github.com/libjxl/libjxl/archive/v" .. version .. ".tar.gz",
			name = "libjxl-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/libjxl/testdata/archive/" .. testdata_commit .. ".tar.gz",
			name = "libjxl-testdata-" .. testdata_commit .. ".tar.gz",
			sha512 = testdata_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/brotli:dev",
					"zoi:@core/cmake",
					-- the API reference
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/giflib:dev",
					"zoi:@core/gtest:dev",
					"zoi:@core/highway:dev",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/graphviz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/brotli:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/highway",
					"zoi:@core/lcms2",
				},
			},
			dev = {
				required = {
					-- its .pc files require theirs
					"zoi:@core/brotli:dev",
					"zoi:@core/highway:dev",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjxl",
				},
			},
			tools = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/giflib",
					"zoi:@core/glibc",
					"zoi:@core/highway",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl",
					"zoi:@core/libpng",
				},
			},
			docs = {},
		},
	},
})

local src = "libjxl-" .. version

function prepare()
	once.run("prepared", function()
		-- Upstream's test images, where the testdata submodule would be.
		sh.run([[
			rmdir "$SRC/testdata"
			ln -s "../testdata-$COMMIT" "$SRC/testdata"
		]], { SRC = src, COMMIT = testdata_commit })
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			export CFLAGS="${CFLAGS:-} -DNDEBUG" CXXFLAGS="${CXXFLAGS:-} -DNDEBUG"
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DBUILD_SHARED_LIBS=ON -DBUILD_TESTING=ON \
				-DJPEGXL_BUNDLE_LIBPNG=OFF -DJPEGXL_ENABLE_BENCHMARK=OFF -DJPEGXL_ENABLE_EXAMPLES=OFF \
				-DJPEGXL_ENABLE_FUZZERS=OFF -DJPEGXL_ENABLE_OPENEXR=OFF -DJPEGXL_ENABLE_PLUGINS=OFF \
				-DJPEGXL_ENABLE_VIEWERS=OFF -DJPEGXL_ENABLE_JNI=OFF -DJPEGXL_ENABLE_DOXYGEN=ON \
				-DJPEGXL_ENABLE_MANPAGES=ON -DJPEGXL_ENABLE_SJPEG=OFF -DJPEGXL_ENABLE_SKCMS=OFF \
				-DJPEGXL_FORCE_SYSTEM_BROTLI=ON -DJPEGXL_FORCE_SYSTEM_GTEST=ON \
				-DJPEGXL_FORCE_SYSTEM_HWY=ON -DJPEGXL_FORCE_SYSTEM_LCMS2=ON -Wno-dev
			cmake --build build -j"$(nproc)"
			cmake --build build --target doc
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no static
	-- libraries.
	sh.run([[
		DESTDIR="$ROOT" cmake --install build
		rm -f "$ROOT"/usr/lib/*.a
	]])
	if sub == "main" then
		files.keep({ "usr/lib/libjxl*.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libjxl*.so", "usr/lib/pkgconfig" })
	elseif sub == "tools" then
		files.keep({ "usr/bin", "usr/share/man/man1" })
	elseif sub == "docs" then
		-- As Arch Linux's libjxl-doc.
		sh.run([[
			install -d "$ROOT/usr/share/doc"
			cp -r build/doc/html "$ROOT/usr/share/doc/libjxl"
		]])
		files.keep({ "usr/share/doc/libjxl" })
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/PATENTS")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Alpine Linux skips one that traps).
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E 'SplinesTest.Drawing'
			readelf -d "$ROOT"/usr/lib/libjxl.so.0.* | grep -q 'libhwy'
		]],
		dev = [[
			test -f "$ROOT/usr/include/jxl/decode.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libjxl)" = "$VER"
		]],
		-- A 16x16 PPM through cjxl (lossless), jxlinfo and djxl comes back
		-- byte for byte.
		tools = [[
			export LD_LIBRARY_PATH="$PWD/build/lib"
			w="$(mktemp -d "$PWD/jxl-test.XXXXXX")"
			{ printf 'P6\n16 16\n255\n'; head -c 768 /dev/zero | tr '\0' '\100'; } > "$w/in.ppm"
			"$ROOT/usr/bin/cjxl" -d 0 "$w/in.ppm" "$w/out.jxl"
			"$ROOT/usr/bin/jxlinfo" "$w/out.jxl" | grep -q '16x16'
			"$ROOT/usr/bin/djxl" "$w/out.jxl" "$w/out.ppm"
			cmp "$w/in.ppm" "$w/out.ppm"
			rm -rf "$w"
		]],
		docs = [[
			test -f "$ROOT/usr/share/doc/libjxl/index.html"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
