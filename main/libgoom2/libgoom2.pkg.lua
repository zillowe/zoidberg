local version = ZOI.VERSION or "2k4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (SourceForge); the hash matches Arch Linux's
-- PKGBUILD (sha512). Upstream signs nothing.
local sha512 =
	"790e3ab8dee122320ad8b3ae15f6a1cd2780222d5ae97979f614f16ba73b4b853960e7945ef9053ad9eddf9e29e69d0c52f0875d07c5c6c7cee41d764bf4ea5f"

-- Goom 2k4, the audio visualization library, as Arch Linux builds it:
-- the library only (no XMMS plug-in, no SDL demo). VLC's Goom
-- visualization uses it (@main/vlc:plugins-visualization).
-- Split into main (the library) and dev (headers, .so link and
-- pkg-config file; Arch keeps them in the one package).

metadata({
	name = "libgoom2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Shared library part of the Goom visualization plugin",
	website = "https://www.ios-software.com/?page=projet&quoi=1",
	git = "https://sourceforge.net/projects/goom/",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jean-Christophe Hoelt and the Goom contributors",
		website = "https://sourceforge.net/projects/goom/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgoom2.so" },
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
			libs = { "libgoom2.so.0" },
			hints = { dnf = "libgoom2", pacman = "libgoom2", apt = "libgoom2-0" },
		},
	},
	tags = { "c", "library", "visualization", "audio" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/goom/goom2k4/0/goom-2k4-0-src.tar.gz",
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
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libgoom2",
				},
			},
		},
	},
})

local src = "goom2k4-0"
local dev_files = {
	"usr/include",
	"usr/lib/libgoom2.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--without-xmms", "--without-sdl" })
		-- It prints its own messages as formats.
		sh.run([[make -C "$SRC" CFLAGS="${CFLAGS:-} -Wno-error=format-security"]], { SRC = src })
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
		-- The staged library renders frames from a sine wave into a 64x64
		-- buffer.
		main = [==[
			# The headers and the .so link are in :dev: a whole copy to build with.
			all="$PWD/all"
			make -C "$SRC" DESTDIR="$all" install >/dev/null
			cat > goom-test.c <<'EOF'
#include <goom/goom.h>
#include <math.h>
int main(void) {
	PluginInfo *g = goom_init(64, 64);
	if (!g) return 1;
	gint16 pcm[2][512];
	for (int i = 0; i < 512; i++) pcm[0][i] = pcm[1][i] = (gint16)(10000 * sin(i / 8.0));
	guint32 *frame = NULL;
	for (int f = 0; f < 4; f++) frame = goom_update(g, pcm, 0, -1, NULL, NULL);
	goom_close(g);
	return frame ? 0 : 2;
}
EOF
			cc -o goom-test goom-test.c -I"$all/usr/include" -L"$all/usr/lib" -lgoom2 -lm
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./goom-test
		]==],
		dev = [==[
			test -f "$ROOT/usr/include/goom/goom.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libgoom2
		]==],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
