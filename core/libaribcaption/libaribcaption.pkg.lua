local version = ZOI.VERSION or "1.1.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.1.1 tag; the hash matches Fedora's sources
-- file (sha512). Upstream signs nothing.
local sha512 =
	"3f3c802ae68734126d9b4a0525b3353af4c1a3807cd21bfa04b89f2092fe565cb2413bcdd0b762313d40b7e0ab75c7e8066bf4a1879c16637f35ee164f6ef6a4"

-- A decoder and renderer of ARIB STD-B24 broadcast captions (Japanese,
-- Brazilian and Philippine digital TV), as Fedora builds it (Arch Linux
-- does not package it): a shared library with the renderer, which finds
-- fonts with Fontconfig and draws them with the system FreeType, and
-- Fedora's patch (patches/) that gives the library a versioned soname.
-- core/ffmpeg links it (--enable-libaribcaption), as Fedora's ffmpeg does.
-- Upstream's tests need Google Test fetched at build time and stay off.
-- Split:
--   main: libaribcaption.so.1
--   dev:  the headers, .so link, pkg-config file and CMake package

metadata({
	name = "libaribcaption",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable ARIB STD-B24 caption decoder and renderer",
	website = "https://github.com/xqq/libaribcaption",
	git = "https://github.com/xqq/libaribcaption",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "xqq and the libaribcaption contributors",
		website = "https://github.com/xqq/libaribcaption",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libaribcaption.so" },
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
			libs = { "libaribcaption.so.1" },
			hints = { dnf = "libaribcaption", apt = "libaribcaption1" },
		},
	},
	tags = { "c++", "library", "subtitles", "broadcast", "video" },
	sources = {
		{
			url = "https://github.com/xqq/libaribcaption/archive/v"
				.. version
				.. "/libaribcaption-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/libaribcaption-version.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/libaribcaption",
				},
			},
		},
	},
	test = {
		required = {
			-- a font for the renderer check
			"zoi:@main/fonts/noto-fonts",
		},
	},
})

local src = "libaribcaption-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i ../libaribcaption-version.patch]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DARIBCC_SHARED_LIBRARY=ON",
			"-DARIBCC_USE_FONTCONFIG=ON",
			"-DARIBCC_USE_FREETYPE=ON",
			"-DARIBCC_USE_EMBEDDED_FREETYPE=OFF",
			"-DARIBCC_BUILD_TESTS=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libaribcaption.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libaribcaption.so", "usr/lib/pkgconfig", "usr/lib/cmake" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libaribcaption.so.1"
			for lib in libfontconfig libfreetype; do
				readelf -d "$ROOT/usr/lib/libaribcaption.so.1" | grep -q "NEEDED.*\[$lib\.so" \
					|| { echo "not linked: $lib" >&2; exit 1; }
			done
		]],
		-- A renderer is set up through the staged headers and library
		-- (Fontconfig and FreeType backends).
		dev = [[
			test -f "$ROOT/usr/include/aribcaption/aribcaption.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libaribcaption)" = "$VER"
			w="$(mktemp -d "$PWD/aribcaption-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <aribcaption/aribcaption.h>
int main(void)
{
	aribcc_context_t *ctx = aribcc_context_alloc();
	aribcc_renderer_t *r;
	if (!ctx)
		return 1;
	r = aribcc_renderer_alloc(ctx);
	if (!r || !aribcc_renderer_initialize(r, ARIBCC_CAPTIONTYPE_CAPTION,
	    ARIBCC_FONTPROVIDER_TYPE_AUTO, ARIBCC_TEXTRENDERER_TYPE_AUTO))
		return 1;
	aribcc_renderer_free(r);
	aribcc_context_free(ctx);
	return 0;
}
EOF
			cc -I"$ROOT/usr/include" "$w/t.c" -o "$w/t" -L"$PWD/build" -laribcaption
			LD_LIBRARY_PATH="$PWD/build" "$w/t"
			rm -rf "$w"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
