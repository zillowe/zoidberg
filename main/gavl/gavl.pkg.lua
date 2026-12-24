local version = ZOI.VERSION or "1.4.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge); the hash matches Alpine Linux's
-- APKBUILD (SHA512). Arch Linux builds 2.0.1 from the git tag, with no
-- tarball hash published for it anywhere, so this is the last release with
-- one (also Fedora's and Gentoo's version). Upstream signs nothing.
local sha512 =
	"beda0073cab865fdb3a55de5d5c800fabcd40b21c5bb5b5f9d43046db3602d8967fb8b893325fcdaca3fa66d978aa3cae79a4a797d43d40ad50ea5af752a650a"

-- gavl, the Gmerlin audio/video library (pixel and sample format
-- conversion, scaling), as Alpine Linux, Fedora and Gentoo build 1.4.0:
-- with Fedora's two C99 fixes (patches/, both upstream since), no build-time
-- CPU tuning (--with-cpuflags=none, as Arch Linux), shared only, and
-- autoreconf for the patched configure.ac. libpng is only used by the test
-- programs and stays off (as Gentoo); the Doxygen reference is not built
-- (its configure switch does nothing in 1.4.0). frei0r's scale0tilt and
-- vectorscope filters use it.
--   main: libgavl.so.1
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "gavl",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Low level library, upon which multimedia APIs can be built",
	website = "https://gmerlin.sourceforge.net/",
	git = "https://github.com/bplaum/gavl",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Burkhard Plaum",
		website = "https://gmerlin.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgavl.so" },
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
			libs = { "libgavl.so.1" },
			hints = { dnf = "gavl", apt = "libgavl1" },
		},
	},
	tags = { "c", "library", "multimedia", "video", "audio" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/gmerlin/gavl-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/ea/gavl-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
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
					"zoi:@main/gavl",
				},
			},
		},
	},
})

local src = "gavl-" .. version
local dev_files = { "usr/include", "usr/lib/libgavl.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/gavl-configure-c99.patch"
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/gavl-c99.patch"
			cd "$SRC"
			sed -i \
				-e 's:AM_CONFIG_HEADER:AC_CONFIG_HEADERS:' \
				-e 's/LQT_TRY_CFLAGS/dnl LQT_TRY_CFLAGS/g' \
				-e 's/LQT_OPT_CFLAGS/dnl LQT_OPT_CFLAGS/g' \
				configure.ac
			autoreconf -fi
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--disable-libpng",
			"--without-doxygen",
			"--with-cpuflags=none",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete; rm -rf "$ROOT/usr/share/doc"]])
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
		-- No upstream test suite: a frame converted between pixel formats
		-- through the staged library.
		main = [[
			lib="$(ls "$ROOT"/usr/lib/libgavl.so.* | head -n1)"
			test -e "$lib"
			cat > t.c <<'EOF2'
#include <gavl/gavl.h>
int main(void) {
	gavl_video_format_t in = { 0 }, out;
	in.frame_width = in.image_width = 16;
	in.frame_height = in.image_height = 16;
	in.pixel_width = in.pixel_height = 1;
	in.pixelformat = GAVL_RGB_24;
	out = in;
	out.pixelformat = GAVL_YUV_420_P;
	gavl_video_converter_t *c = gavl_video_converter_create();
	if (gavl_video_converter_init(c, &in, &out) < 0) return 1;
	gavl_video_frame_t *a = gavl_video_frame_create(&in), *b = gavl_video_frame_create(&out);
	gavl_video_frame_clear(a, &in);
	gavl_video_convert(c, a, b);
	return 0;
}
EOF2
			cc t.c -o t -I"$SRC/include" -I"$SRC" "$lib"
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/gavl/gavl.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gavl)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
