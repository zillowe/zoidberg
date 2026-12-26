local version = ZOI.VERSION or "1.8.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge); the hash matches Alpine
-- Linux's APKBUILD (SHA512; Arch Linux lists its SHA256). Upstream signs
-- nothing.
local sha512 =
	"103fa51f4094af0fe988bf9520e1b9178900f980b72226e64ede60b6b0938a646c670a37372214edb557e492947cd5af5012a3ac906734a5ea83e072f81db583"

-- DevIL, the Developer's Image Library (IL, ILU and ILUT), as Arch Linux
-- builds it: Arch's two upstream patches (patches/: shared-library
-- sonames, and the JasPer 2+ API), libtiff, libpng, JasPer, lcms2 and
-- libjpeg, CMake's policy floor for its old minimum version.
-- AviSynth+'s ImageSeq plugin (ImageReader and ImageWriter) uses it.
--   main: libIL.so.1, libILU.so.1 and libILUT.so.1
--   dev:  the headers, .so links and pkg-config files

metadata({
	name = "devil",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for reading several different image formats",
	website = "https://openil.sourceforge.net/",
	git = "https://github.com/DentonW/DevIL",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Denton Woods and the DevIL contributors",
		website = "https://openil.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libIL.so", "libILU.so", "libILUT.so" },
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
			libs = { "libIL.so.1" },
			hints = { dnf = "DevIL", pacman = "devil", apt = "libdevil1c2" },
		},
	},
	tags = { "c", "library", "image" },
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/openil/DevIL-" .. version .. ".tar.gz",
				"https://distfiles.macports.org/libdevil/DevIL-" .. version .. ".tar.gz",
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@main/jasper:dev",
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
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@main/jasper",
				},
			},
			dev = {
				required = {
					"zoi:@main/devil",
				},
			},
		},
	},
})

-- The tarball unpacks to DevIL/, the CMake project in DevIL/DevIL.
local src = "DevIL"
local dev_files = {
	"usr/include",
	"usr/lib/libIL.so",
	"usr/lib/libILU.so",
	"usr/lib/libILUT.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/soversion.patch"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/jasper.patch"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src .. "/DevIL", "build", {
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	sh.run([[rm -rf "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/DevIL/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No upstream tests (nor in Arch Linux): a generated PNG is loaded
		-- and saved as TIFF through the staged libraries.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			for l in IL ILU ILUT; do
				readelf -d "$ROOT/usr/lib/lib$l.so.1" | grep -q "SONAME.*lib$l.so.1"
			done
			readelf -d "$ROOT/usr/lib/libIL.so.1" | grep -q 'NEEDED.*libjasper'
			cat > t.c <<'EOF2'
#include <IL/il.h>
int main(void) {
	ilInit();
	ILuint img;
	ilGenImages(1, &img);
	ilBindImage(img);
	static ILubyte px[16 * 16 * 3];
	if (!ilTexImage(16, 16, 1, 3, IL_RGB, IL_UNSIGNED_BYTE, px)) return 1;
	ilEnable(IL_FILE_OVERWRITE);
	if (!ilSaveImage("t.png")) return 1;
	ilDeleteImages(1, &img);
	ilGenImages(1, &img);
	ilBindImage(img);
	if (!ilLoadImage("t.png")) return 1;
	if (ilGetInteger(IL_IMAGE_WIDTH) != 16) return 1;
	return ilSaveImage("t.tif") ? 0 : 1;
}
EOF2
			cc t.c -o t -I"$SRC/DevIL/include" -L"$ROOT/usr/lib" -l:libIL.so.1
			./t
			test -s t.tif
			rm t.c t t.png t.tif
		]],
		dev = [[
			test -f "$ROOT/usr/include/IL/il.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" IL
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
