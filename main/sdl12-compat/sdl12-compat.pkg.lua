local version = ZOI.VERSION or "1.2.78"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; the hash
-- matches Arch Linux's PKGBUILD (sha256). Upstream signs nothing.
local sha256 =
	"40ec5f0bab13a217ffae7aab0c450f1f798761e91fb185051b5211925c9da11a"

-- sdl12-compat, the SDL 1.2 API on SDL 2 (here SDL 2 is itself
-- @core/sdl2-compat on SDL 3), as Arch Linux builds it: libSDL-1.2 with
-- sdl-config and the pkg-config file, and GLU for its OpenGL clients.
-- SDL_image 1.2 (@main/sdl_image) and VLC's SDL image decoder build on
-- it.
-- Split into main (the library) and dev (headers, .so link, sdl-config,
-- aclocal macros and pkg-config file; Arch keeps them in the one
-- package).

metadata({
	name = "sdl12-compat",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An SDL-1.2 compatibility layer that uses SDL 2.0 behind the scenes",
	website = "https://github.com/libsdl-org/sdl12-compat",
	git = "https://github.com/libsdl-org/sdl12-compat",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ryan C. Gordon and the SDL developers",
		website = "https://www.libsdl.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "sdl-config" },
	},
	sub_provides = {
		main = { "libSDL-1.2.so" },
		-- A link to sdl12_compat.pc, which Zoi records since 1.42.0.
		dev = { "pkgconfig:sdl = " .. version },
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
			libs = { "libSDL-1.2.so.0" },
			hints = { dnf = "sdl12-compat", pacman = "sdl12-compat", apt = "libsdl1.2debian" },
		},
	},
	tags = { "c", "library", "sdl", "multimedia", "games" },
	sources = {
		{
			url = "https://github.com/libsdl-org/sdl12-compat/archive/refs/tags/release-" .. version .. ".tar.gz",
			name = "sdl12-compat-release-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/sdl2-compat:dev",
					"zoi:@main/glu",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/sdl2-compat",
					"zoi:@main/glu",
				},
			},
			dev = {
				required = {
					"zoi:@main/sdl12-compat",
				},
			},
		},
	},
})

local src = "sdl12-compat-release-" .. version
local dev_files = {
	"usr/bin/sdl-config",
	"usr/include",
	"usr/lib/libSDL.so",
	"usr/lib/pkgconfig",
	"usr/share/aclocal",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DSDL12TESTS=OFF", "-DSTATICDEVEL=OFF" })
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

	zlicense(src .. "/LICENSE.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library, on SDL 2 and SDL 3's dummy video driver: SDL 1.2
		-- initializes, sets a video mode and fills a surface.
		main = [==[
			cat > sdl12-test.c <<'EOF'
#include <SDL/SDL.h>
int main(int argc, char **argv) {
	if (SDL_Init(SDL_INIT_VIDEO) != 0) return 1;
	SDL_Surface *s = SDL_SetVideoMode(32, 32, 32, SDL_SWSURFACE);
	if (!s) return 2;
	if (SDL_FillRect(s, NULL, SDL_MapRGB(s->format, 255, 0, 0)) != 0) return 3;
	const SDL_version *v = SDL_Linked_Version();
	SDL_Quit();
	return (v->major == 1 && v->minor == 2) ? 0 : 4;
}
EOF
			cc -o sdl12-test sdl12-test.c -I"$SRC/include" -L"$ROOT/usr/lib" -l:libSDL-1.2.so.0
			SDL_VIDEODRIVER=dummy LD_LIBRARY_PATH="$ROOT/usr/lib" ./sdl12-test
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/SDL/SDL.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" sdl
			"$ROOT/usr/bin/sdl-config" --version | grep -q '^1\.2\.'
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
