local version = ZOI.VERSION or "4.3.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; hashed from a download: no
-- distribution publishes a hash of it. Upstream signs nothing.
local sha512 =
	"92f22980c25f838862896ed9522c779c85b9e19ff06feeee294bf912c0761aaf106ea000c3cdeec05e07ee32e920176ed007c35432f0a0714f41a656ce468f2e"

-- JasPer, the JPEG 2000 Part 1 codec, as Arch Linux builds it: shared,
-- libjpeg support, the OpenGL viewer jiv (freeglut, GLU), no RPATH, fat LTO
-- objects, upstream's tests, and the Doxygen API reference split off as
-- Arch's jasper-doc. GraphicsMagick reads and writes JPEG 2000 with it.
--   main: libjasper.so.8, jasper, imginfo, imgcmp and jiv
--   dev:  the headers, .so link and pkg-config file
--   docs: the HTML API reference [jasper-doc]

metadata({
	name = "jasper",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Software-based implementation of the codec specified in the JPEG-2000 Part-1 standard",
	website = "https://jasper-software.github.io/jasper/",
	git = "https://github.com/jasper-software/jasper",
	license = "LicenseRef-JasPer2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael D. Adams",
		website = "https://jasper-software.github.io/jasper/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "jasper", "imginfo", "imgcmp", "jiv" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libjasper.so" },
		dev = {},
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
			libs = { "libjasper.so.8" },
			hints = { dnf = "jasper-libs", pacman = "jasper" },
		},
	},
	tags = { "c", "library", "image", "jpeg2000" },
	sources = {
		{
			url = "https://github.com/jasper-software/jasper/archive/version-"
				.. version
				.. "/jasper-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/ninja",
					"zoi:@core/xorg/libxmu:dev",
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
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@main/freeglut",
					"zoi:@main/glu",
					"zoi:@main/libglvnd",
				},
			},
			dev = {
				required = {
					"zoi:@main/jasper",
				},
			},
			docs = {},
		},
	},
})

local src = "jasper-version-" .. version
local dev_files = { "usr/include", "usr/lib/libjasper.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[sed -r 's|(CMAKE_SKIP_BUILD_RPATH) FALSE|\1 TRUE|g' -i "$SRC/CMakeLists.txt"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[
			export CFLAGS="${CFLAGS:-} -ffat-lto-objects"
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None \
				-DJAS_ENABLE_OPENGL=ON \
				-DJAS_ENABLE_LIBJPEG=ON \
				-DJAS_ENABLE_AUTOMATIC_DEPENDENCIES=OFF \
				-DCMAKE_SKIP_RPATH=ON \
				-DJAS_ENABLE_SHARED=ON
		]], { SRC = src })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then a PNM image
		-- round-trips through JPEG 2000 with the staged jasper.
		main = [[
			LD_LIBRARY_PATH="$PWD/build/src/libjasper" ctest --test-dir build --output-on-failure -j1
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			printf 'P5\n8 8\n255\n' > t.pgm
			head -c 64 /dev/urandom >> t.pgm
			"$ROOT/usr/bin/jasper" --input t.pgm --output t.jp2 --output-format jp2
			"$ROOT/usr/bin/imginfo" -f t.jp2 | grep -q '8 8'
			"$ROOT/usr/bin/jasper" --input t.jp2 --output t2.pgm --output-format pnm
			"$ROOT/usr/bin/imgcmp" -f t.pgm -F t2.pgm -m mse | grep -q '^0'
			readelf -d "$ROOT/usr/bin/jiv" | grep -q 'NEEDED.*libglut'
			rm t.pgm t2.pgm t.jp2
		]],
		dev = [[
			test -f "$ROOT/usr/include/jasper/jasper.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion jasper)" = "$VER"
		]],
		docs = [[
			ls -d "$ROOT"/usr/share/doc/*/html >/dev/null
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
