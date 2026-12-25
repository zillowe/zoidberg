local version = ZOI.VERSION or "0.5.4"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Alpine Linux's APKBUILD
-- (SHA512; Arch Linux's libcgif lists the SHA256 of the same archive).
-- Upstream signs nothing.
local sha512 =
	"f0db0b08b12cebe6d4b0cd695fb24e37a170e57b36cd873a18ac6114c76a5dd082af5f5c5e8452bd9f2e3bb31d943d1692351300bfde5a00a7768a5dea1e146a"

-- cgif, a fast and lightweight GIF encoder, as Arch Linux builds it (its
-- libcgif package): Meson, shared, with upstream's tests. libvips saves
-- GIF with it.
--   main: libcgif.so.0
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "cgif",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A fast and lightweight GIF encoding library",
	website = "https://github.com/dloebl/cgif",
	git = "https://github.com/dloebl/cgif",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Löbl",
		website = "https://github.com/dloebl/cgif",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libcgif.so" },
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
			libs = { "libcgif.so.0" },
			hints = { dnf = "cgif", pacman = "libcgif", apt = "libcgif0" },
		},
	},
	tags = { "c", "library", "image", "gif" },
	sources = {
		{
			url = "https://github.com/dloebl/cgif/archive/v" .. version .. "/cgif-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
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
					"zoi:@main/cgif",
				},
			},
		},
	},
})

local src = "cgif-" .. version
local dev_files = { "usr/include", "usr/lib/libcgif.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dtests=true", "-Dexamples=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then a two-frame
		-- animation written through the staged library.
		main = [[
			meson test -C build --print-errorlogs
			cat > t.c <<'EOF2'
#include <cgif.h>
#include <string.h>
int main(void) {
	uint8_t pal[] = { 0, 0, 0, 255, 255, 255 };
	CGIF_Config gc;
	memset(&gc, 0, sizeof gc);
	gc.width = 8; gc.height = 8; gc.pGlobalPalette = pal; gc.numGlobalPaletteEntries = 2;
	gc.path = "t.gif";
	CGIF *g = cgif_newgif(&gc);
	if (!g) return 1;
	uint8_t px[64];
	for (int f = 0; f < 2; f++) {
		CGIF_FrameConfig fc;
		memset(&fc, 0, sizeof fc);
		memset(px, f, sizeof px);
		fc.pImageData = px;
		if (cgif_addframe(g, &fc) != CGIF_OK) return 1;
	}
	return cgif_close(g) == CGIF_OK ? 0 : 1;
}
EOF2
			cc t.c -o t -I"$SRC/inc" -L"$ROOT/usr/lib" -l:libcgif.so.0
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			head -c 6 t.gif | grep -q 'GIF89a'
			rm t.c t t.gif
		]],
		dev = [[
			test -f "$ROOT/usr/include/cgif.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion cgif)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
