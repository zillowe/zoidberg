local version = ZOI.VERSION or "2.5.4"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for GitHub's archive of
-- the tag. Upstream publishes no signature.
local sha512 =
	"702a10e20caaf8209684ded7c9fcf32f5ba6a972cf2d9fcf2611cdc6a446d2c3bb60324205758e6b6f92278c8cf4ef0fbae511e6ffb45ed6e8df514db0c6ab25"

-- As Arch Linux builds it (CMake, shared only, the bundled third-party
-- libraries removed so the system's libpng, libtiff and Little CMS are
-- used), with Alpine Linux's two security fixes from upstream (patches/).
-- The Doxygen API documentation is not built. Split as Alpine Linux:
--   main:  libopenjp2.so.7
--   dev:   the headers, libopenjp2.so, pkg-config and CMake files
--   tools: opj_compress, opj_decompress and opj_dump
-- core/ffmpeg links it (--enable-libopenjpeg).

metadata({
	name = "openjpeg2",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "JPEG 2000 image codec library",
	website = "https://www.openjpeg.org/",
	git = "https://github.com/uclouvain/openjpeg",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The OpenJPEG contributors (Université catholique de Louvain)",
		website = "https://www.openjpeg.org/",
	},
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "opj_compress", "opj_decompress", "opj_dump" },
	},
	sub_provides = {
		main = { "libopenjp2.so" },
		dev = {},
		tools = {},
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
			libs = { "libopenjp2.so.7" },
			hints = { dnf = "openjpeg2", pacman = "openjpeg2", apt = "libopenjp2-7" },
		},
		tools = {
			commands = { "opj_compress", "opj_decompress" },
			hints = { dnf = "openjpeg2-tools", pacman = "openjpeg2", apt = "libopenjp2-tools" },
		},
	},
	tags = { "c", "library", "cli", "graphics", "image", "jpeg2000" },
	sources = {
		{
			url = "https://github.com/uclouvain/openjpeg/archive/v" .. version .. ".tar.gz",
			name = "openjpeg-v" .. version .. ".tar.gz",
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
					"zoi:@core/lcms2:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/openjpeg2",
					-- its CMake package stops when the tools are missing
					"zoi:@core/openjpeg2:tools",
				},
			},
			tools = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/openjpeg2",
				},
			},
		},
	},
})

local src = "openjpeg-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
			# As Arch Linux: no bundled third-party libraries.
			for d in "$SRC"/thirdparty/*/; do rm -rf "$d"; done
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DBUILD_SHARED_LIBS=ON -DBUILD_STATIC_LIBS=OFF \
				-DBUILD_DOC=OFF -DBUILD_THIRDPARTY=OFF
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	if sub == "main" then
		files.keep({ "usr/lib/libopenjp2.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libopenjp2.so", "usr/lib/pkgconfig", "usr/lib/cmake" })
	elseif sub == "tools" then
		files.keep({ "usr/bin" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libopenjp2.so.7"
			readelf -d "$ROOT/usr/lib/libopenjp2.so.7" | grep -q 'SONAME.*libopenjp2.so.7'
		]],
		dev = [[
			test -f "$ROOT"/usr/include/openjpeg-*/openjpeg.h
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libopenjp2)" = "$VER"
		]],
		-- A 32x32 grey PGM through opj_compress (lossless) and
		-- opj_decompress comes back with the same pixels (the header
		-- gets a comment); opj_dump reads the
		-- codestream.
		tools = [[
			export LD_LIBRARY_PATH="$PWD/build/bin"
			w="$(mktemp -d "$PWD/opj-test.XXXXXX")"
			{ printf 'P5\n32 32\n255\n'; head -c 1024 /dev/zero | tr '\0' '\140'; } > "$w/in.pgm"
			"$ROOT/usr/bin/opj_compress" -i "$w/in.pgm" -o "$w/out.j2k"
			"$ROOT/usr/bin/opj_decompress" -i "$w/out.j2k" -o "$w/out.pgm"
			tail -c 1024 "$w/in.pgm" > "$w/in.raw"
			tail -c 1024 "$w/out.pgm" | cmp "$w/in.raw" -
			"$ROOT/usr/bin/opj_dump" -i "$w/out.j2k" | grep -q 'x1=32'
			rm -rf "$w"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
