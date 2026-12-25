local version = ZOI.VERSION or "0.3.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (VideoLAN's contrib mirror, upstream's Google Code
-- downloads being gone); the hash matches Arch Linux's PKGBUILD
-- (sha256). Upstream signs nothing.
local sha256 =
	"7342b255fb476d75b08dd4c56d5ce580f39b1c71c42e99fb7af9d999725d4166"

-- libtiger, the rendering library for Kate streams (on Pango and cairo),
-- as Arch Linux builds it, without the Doxygen reference. VLC's Kate
-- decoder renders with it (@main/vlc:plugin-kate).
-- Split into main (the library) and dev (header, .so link and pkg-config
-- file; Arch keeps them in the one package).

metadata({
	name = "libtiger",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A rendering library for Kate streams using Pango and Cairo",
	website = "https://code.google.com/archive/p/libtiger/",
	git = "https://code.google.com/archive/p/libtiger/",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vincent Penquerc'h",
		website = "https://code.google.com/archive/p/libtiger/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libtiger.so" },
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
			libs = { "libtiger.so.5" },
			hints = { dnf = "libtiger", pacman = "libtiger", apt = "libtiger5" },
		},
	},
	tags = { "c", "library", "subtitles", "rendering" },
	sources = {
		{
			url = "https://download.videolan.org/contrib/tiger/libtiger-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/cairo:dev",
					"zoi:@main/libkate:dev",
					"zoi:@main/pango:dev",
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
					"zoi:@main/cairo",
					"zoi:@main/libkate",
					"zoi:@main/pango",
				},
			},
			dev = {
				required = {
					"zoi:@main/libkate:dev",
					"zoi:@main/libtiger",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
})

local src = "libtiger-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libtiger.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-doc" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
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
		-- A renderer is created on a cairo image surface with the staged
		-- library, renders an empty frame and is destroyed.
		main = [==[
			cat > tiger-test.c <<'EOF'
#include <tiger/tiger.h>
#include <stdlib.h>
int main(void) {
	tiger_renderer *tr = NULL;
	if (tiger_renderer_create(&tr) < 0 || !tr) return 1;
	unsigned char *px = calloc(64 * 64, 4);
	if (tiger_renderer_set_buffer(tr, px, 64, 64, 64 * 4, 0) < 0) return 2;
	if (tiger_renderer_update(tr, 0.0, 1) < 0) return 3;
	if (tiger_renderer_render(tr) < 0) return 4;
	tiger_renderer_destroy(tr);
	free(px);
	return 0;
}
EOF
			cc -o tiger-test tiger-test.c -I"$SRC/include" $(pkg-config --cflags kate pangocairo) \
				-L"$ROOT/usr/lib" -l:libtiger.so.5 $(pkg-config --libs kate pangocairo)
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./tiger-test
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/tiger/tiger.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion tiger)" = "$VER"
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
