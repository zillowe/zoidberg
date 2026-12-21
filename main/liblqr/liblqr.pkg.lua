local version = ZOI.VERSION or "0.4.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest (sha512).
-- Upstream publishes no signature (Arch Linux builds the git tag).
local sha512 =
	"665a37a0ea2c7655cfbaaf5efe15633ccec28ddd525358d8f3d7aadc77586283867ed77f7a2d829aabe97c2a57cc6a8932dcd9cbea4bfd1d3e095d64eb974aac"

-- Liquid Rescale (seam carving), as Arch Linux builds it (C as gnu17), for
-- ImageMagick's -liquid-rescale.
-- Split into main (liblqr-1) and dev (headers, .so link and pkg-config
-- file).

metadata({
	name = "liblqr",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Seam-carving C/C++ library called Liquid Rescale",
	website = "https://liblqr.wikidot.com/",
	git = "https://github.com/carlobaldassi/liblqr",
	license = "LGPL-3.0-or-later OR GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Carlo Baldassi",
		website = "https://liblqr.wikidot.com/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "liblqr-1.so" },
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
			libs = { "liblqr-1.so.0" },
			hints = { dnf = "liblqr-1", pacman = "liblqr", apt = "liblqr-1-0" },
		},
	},
	tags = { "c", "library", "image", "resize" },
	sources = {
		{
			url = "https://liblqr.wikidot.com/local--files/en:download-page/liblqr-1-" .. version .. ".tar.bz2",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/liblqr",
				},
			},
		},
	},
})

local src = "liblqr-1-" .. version
local dev_files = { "usr/include", "usr/lib/liblqr-1.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			CFLAGS="${CFLAGS:-} -std=gnu17" ./configure --prefix=/usr --disable-static
		]],
			{ SRC = src }
		)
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
	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No test suite: a small program seam-carves a generated image with
		-- the just-built library.
		main = [[
			test -e "$ROOT/usr/lib/liblqr-1.so.0"
			cat > lqr-test.c <<'EOF'
#include <lqr.h>
#include <stdlib.h>
int main(void) {
	int w = 32, h = 16;
	guchar *buf = g_malloc(w * h * 3);
	for (int i = 0; i < w * h * 3; i++) buf[i] = (guchar)(i * 7);
	LqrCarver *c = lqr_carver_new(buf, w, h, 3);
	if (lqr_carver_init(c, 1, 0.0) != LQR_OK) return 1;
	if (lqr_carver_resize(c, 24, 16) != LQR_OK) return 2;
	if (lqr_carver_get_width(c) != 24) return 3;
	lqr_carver_destroy(c);
	return 0;
}
EOF
			cc -o lqr-test lqr-test.c -I"$SRC/lqr" -I"$SRC" -L"$SRC/lqr/.libs" -llqr-1 \
				$(pkg-config --cflags --libs glib-2.0)
			LD_LIBRARY_PATH="$PWD/$SRC/lqr/.libs" ./lqr-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/lqr-1/lqr.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion lqr-1)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
