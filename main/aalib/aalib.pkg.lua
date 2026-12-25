local version = ZOI.VERSION or "1.4rc5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge); the hash matches Gentoo's
-- Manifest (SHA512). Arch Linux lists a BLAKE2 sum of the same file.
-- Upstream signs nothing.
local sha512 =
	"3e4506eccce3b81ccbbb79a4a1b90abd39e2259e6043fde90f70b9ca279bd4c37758a047167267b97c4ec92f64fb17c7c8f548114f0d0c6e78ddb9463b5f1299"

-- AA-lib, the ASCII art graphics library, as Arch Linux builds it: with
-- Arch's nine patches (patches/: autoconf macro quoting and prefix, C99
-- and compiler-warning fixes, opaque ncurses, aspect-ratio rendering, the
-- KEY_MOUSE typo), its Gpm_Wgetch fix, autoreconf, and the X11, curses,
-- S-Lang and Linux console/gpm drivers. gst-plugins-good's aasink uses it.
--   main: libaa.so.1, the demo programs (aafire, aainfo, aasavefont,
--         aatest) and the info manual
--   dev:  the header, .so link, aalib-config and the autoconf macro

metadata({
	name = "aalib",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "ASCII art graphic library",
	website = "https://aa-project.sourceforge.net/aalib/",
	git = "https://sourceforge.net/projects/aa-project/",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jan Hubicka and Kamil Toman",
		website = "https://aa-project.sourceforge.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "aafire", "aainfo", "aasavefont", "aatest" },
		dev = { "aalib-config" },
	},
	sub_provides = {
		main = { "libaa.so" },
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
			libs = { "libaa.so.1" },
			hints = { dnf = "aalib-libs", pacman = "aalib", apt = "libaa1" },
		},
	},
	tags = { "c", "library", "graphics", "ascii-art" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/aa-project/aalib-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/e2/aalib-" .. version .. ".tar.gz",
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
					"zoi:@core/gpm",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/slang",
					"zoi:@core/texinfo",
					"zoi:@core/xorg/libx11:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gpm",
					"zoi:@core/ncurses",
					"zoi:@core/slang",
					"zoi:@core/xorg/libx11",
				},
			},
			dev = {
				required = {
					"zoi:@main/aalib",
				},
			},
		},
	},
})

-- The tarball unpacks to aalib-1.4.0.
local src = "aalib-1.4.0"
local dev_files = {
	"usr/bin/aalib-config",
	"usr/include",
	"usr/lib/libaa.so",
	"usr/share/aclocal",
}
-- Arch Linux's patches, in its order, with their -p levels.
local patches = {
	{ "aclocal-fixes.patch", 0 },
	{ "aalib-m4.patch", 0 },
	{ "aalib-c99.patch", 1 },
	{ "aalib-free-offset-pointer.patch", 1 },
	{ "aalib-key-down-OOB.patch", 1 },
	{ "aalib-aalinuxkbd-return.patch", 1 },
	{ "aalib-opaque-ncurses-fix.patch", 1 },
	{ "aalib-fix-aarender.patch", 1 },
	{ "aalib-mouse.patch", 1 },
}

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np"$LEVEL" -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p[1], LEVEL = tostring(p[2]) })
		end
		sh.run([[
			cd "$SRC"
			sed -i 's/Gpm_Wgetch(stdscr)/Gpm_Wgetch()/' src/aacurkbd.c
			autoreconf -fiv
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--with-curses-driver",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete; rm -f "$ROOT/usr/share/info/dir"]])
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
		-- No upstream tests: the staged library links its X11, curses,
		-- S-Lang and gpm drivers and renders a gradient with its memory
		-- driver.
		main = [[
			lib="$ROOT/usr/lib/libaa.so.1"
			for n in libX11 libncurses libslang libgpm; do
				readelf -d "$lib" | grep -q "NEEDED.*$n"
			done
			cat > t.c <<'EOF2'
#include <aalib.h>
#include <string.h>
int main(void) {
	aa_context *c = aa_init(&mem_d, &aa_defparams, NULL);
	if (!c) return 1;
	for (int y = 0; y < aa_imgheight(c); y++)
		for (int x = 0; x < aa_imgwidth(c); x++)
			aa_putpixel(c, x, y, x * 255 / aa_imgwidth(c));
	aa_render(c, &aa_defrenderparams, 0, 0, aa_scrwidth(c), aa_scrheight(c));
	int ok = strspn((char *)aa_text(c), " ") < (size_t)aa_scrwidth(c);
	aa_close(c);
	return ok ? 0 : 1;
}
EOF2
			cc t.c -o t -I"$SRC/src" -L"$ROOT/usr/lib" -l:libaa.so.1
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
			test -x "$ROOT/usr/bin/aafire"
		]],
		dev = [[
			test -f "$ROOT/usr/include/aalib.h"
			test -f "$ROOT/usr/share/aclocal/aalib.m4"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
