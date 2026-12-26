local version = ZOI.VERSION or "3.2.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512, SDL3_ttf). Pinned by hash only: it is signed with Sam
-- Lantinga's DSA-1024 key (1528635D8053A57F77D1E08630A59377A7763BE6, listed
-- by Arch Linux), which Zoi rejects.
local sha512 = "3cbab124642e23bd751f5a919c0094c8f9e004b566fbd57e6a61f92d0c8d0a14b9b6613faaff8093c4e523a81f07a4145870c29e1eb66eb5b5a5ff2c37c0806b"

-- TrueType font rendering for SDL 3, as Arch Linux builds it: SDL3_ttf on
-- the system FreeType and HarfBuzz (text shaping), with its CMake and
-- pkg-config files. FreeRDP's SDL client draws its dialogs with it. Unlike
-- Arch Linux, and as Fedora builds it, color emoji (OpenType SVG glyphs) are
-- drawn through the system plutosvg (-DSDLTTF_PLUTOSVG=ON); no vendored
-- libraries (-DSDLTTF_VENDORED=OFF) and no sample programs.
--   main: the library
--   dev:  headers, .so link, CMake and pkg-config files

metadata({
	name = "sdl3_ttf",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A library that allows you to use TrueType fonts in your SDL applications (Version 3)",
	website = "https://github.com/libsdl-org/SDL_ttf",
	git = "https://github.com/libsdl-org/SDL_ttf",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sam Lantinga and the SDL contributors",
		website = "https://www.libsdl.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libSDL3_ttf.so" },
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
			libs = { "libSDL3_ttf.so.0" },
			hints = { dnf = "SDL3_ttf", pacman = "sdl3_ttf", apt = "libsdl3-ttf0" },
		},
	},
	tags = { "c", "library", "sdl", "fonts" },
	sources = {
		{
			url = "https://github.com/libsdl-org/SDL_ttf/releases/download/release-"
				.. version
				.. "/SDL3_ttf-"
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
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/harfbuzz",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/sdl3:dev",
					"zoi:@main/plutosvg:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
					"zoi:@core/sdl3",
					"zoi:@main/plutosvg",
				},
			},
			dev = {
				required = {
					-- its .pc file requires theirs
					"zoi:@core/sdl3:dev",
					"zoi:@main/plutosvg:dev",
					"zoi:@main/sdl3_ttf",
				},
			},
		},
	},
})

local src = "SDL3_ttf-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libSDL3_ttf.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DSDLTTF_VENDORED=OFF",
			"-DSDLTTF_HARFBUZZ=ON",
			"-DSDLTTF_PLUTOSVG=ON",
			"-DSDLTTF_SAMPLES=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library initialises and links HarfBuzz and plutosvg.
		main = [[
			test -e "$ROOT/usr/lib/libSDL3_ttf.so.0"
			readelf -d "$ROOT/usr/lib/libSDL3_ttf.so.0" | grep -q 'libharfbuzz'
			readelf -d "$ROOT/usr/lib/libSDL3_ttf.so.0" | grep -q 'libplutosvg'
			w="$(mktemp -d "$PWD/ttf-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <SDL3_ttf/SDL_ttf.h>
int main(void)
{
	if (!TTF_Init())
		return 1;
	TTF_Quit();
	return 0;
}
EOF
			cc -I"$SRC/include" $(pkg-config --cflags sdl3) "$w/t.c" -o "$w/t" \
				-L"$ROOT/usr/lib" -l:libSDL3_ttf.so.0 $(pkg-config --libs sdl3)
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/SDL3_ttf/SDL_ttf.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion sdl3-ttf)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
