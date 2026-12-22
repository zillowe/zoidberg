local version = ZOI.VERSION or "0.6.6"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Fedora's sources file.
-- Arch Linux builds the git tag signed by Michael Pyne, which needs a
-- checkout.
local sha512 =
	"3359fe2524773cbb04986893d06f178f820fcc8ba93cec5cb824aebe9bf260c597e130e2ff9c900cf45cc3dc6ce520c812652e3313a6c86a74c6dc5d2b30b3e2"

-- Game Music Emu, as Arch Linux builds it (the shared library with every
-- emulator and zlib for compressed files), without the SDL player demo:
-- Arch Linux builds it with SDL2 but installs nothing of it, so
-- @core/sdl2-compat is left out. main has libgme; dev the headers, .so link
-- and pkg-config file.

metadata({
	name = "libgme",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Video game music file emulation and playback library",
	website = "https://github.com/libgme/game-music-emu",
	git = "https://github.com/libgme/game-music-emu",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shay Green, Michael Pyne and the Game Music Emu contributors",
		website = "https://github.com/libgme/game-music-emu",
	},
	-- main: libgme.so.0
	-- dev: the headers, libgme.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgme.so" },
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
			libs = { "libgme.so.0" },
			hints = { dnf = "game-music-emu", pacman = "libgme", apt = "libgme0" },
		},
	},
	tags = {
		"c++",
		"library",
		"audio",
		"emulation",
	},
	sources = {
		{
			url = "https://github.com/libgme/game-music-emu/archive/" .. version .. "/game-music-emu-" .. version .. ".tar.gz",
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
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
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/libgme",
				},
			},
		},
	},
})

local src = "game-music-emu-" .. version
local dev_files = { "usr/include", "usr/lib/libgme.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DGME_BUILD_SHARED=ON",
			"-DGME_BUILD_STATIC=OFF",
			"-DGME_BUILD_EXAMPLES=OFF",
			"-DGME_BUILD_TESTING=OFF",
			"-DGME_ENABLE_UBSAN=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/license.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- No upstream tests: a program that lists the emulated systems through
	-- the staged library.
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libgme.so.0"
			cat > t.c <<'EOF'
#include <gme/gme.h>
int main(void) {
	int n = 0;
	for (gme_type_t const *t = gme_type_list(); *t; t++) n++;
	return n >= 8 ? 0 : 1;
}
EOF
			mkdir -p inc/gme && cp "$SRC"/gme/gme.h inc/gme/
			cc t.c -o t -Iinc -L"$ROOT/usr/lib" -l:libgme.so.0
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm -r t.c t inc
		]],
		dev = [[
			test -f "$ROOT/usr/include/gme/gme.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libgme)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
