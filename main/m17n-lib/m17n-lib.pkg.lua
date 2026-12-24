local version = ZOI.VERSION or "1.8.7"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (the m17n project's Savannah downloads); the
-- hash matches Fedora's sources file (sha512), and the tarball is checked
-- against its signature. It is made by Mike Fabian, m17n's maintainer,
-- whose key is in Savannah's keyring of the project's members (the
-- committed key is keys.openpgp.org's copy, whose expiry is extended to
-- 2030; Arch Linux builds the git tag).
local sha512 =
	"eb6bd2198642676ba4e96705dc9292104c0ac5829807667fed1fd1cc878c05821792f2393fcab474d58e1083b4e703295854fc0e7c95c31b37acff7cedd30e76"
-- Mike Fabian, who signs m17n releases.
local signing_keys = { "1038AFCA745D84B3B422AE2E6F0ADE6E8BB76242" }

-- m17n-lib, the multilingual text processing library: the core and the
-- input method engine (libm17n-core, libm17n) that read the m17n
-- database (@main/m17n-db), the font layout engine (libm17n-flt) and the
-- GUI library (libm17n-gui, with its X (Xft, fontconfig, FreeType, libotf
-- from @main/libotf) and GD drivers), FriBidi and libthai for
-- bidirectional and Thai text, libxml2, and the Anthy input module (on
-- Anthy Unicode, @main/anthy-unicode, as Fedora builds it), with the
-- m17n-conv, m17n-date, m17n-dump, m17n-edit and m17n-view tools, as Arch
-- Linux builds it (configure finds each library). The ispell input
-- module is removed, as Fedora removes it: ispell is not packaged, and
-- the module needs the ispell program. Fcitx 5's m17n engine
-- (@main/fcitx5/m17n) and IBus's are built on it. Upstream has no test
-- suite; test() opens an input method of the database with the built
-- library.
-- Split into main (the libraries, modules and tools) and dev (headers,
-- .so links and pkg-config files; Arch keeps them in the one package).

metadata({
	name = "m17n-lib",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Multilingual text processing library (runtimes)",
	website = "https://www.nongnu.org/m17n/",
	git = "https://git.savannah.nongnu.org/git/m17n/m17n-lib.git",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The m17n project",
		website = "https://www.nongnu.org/m17n/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "m17n-conv", "m17n-date", "m17n-dump", "m17n-edit", "m17n-view" },
		dev = {},
	},
	sub_provides = {
		main = { "libm17n.so", "libm17n-core.so", "libm17n-flt.so", "libm17n-gui.so" },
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
			libs = { "libm17n.so.0" },
			hints = { dnf = "m17n-lib", pacman = "m17n-lib", apt = "libm17n-0" },
		},
	},
	tags = { "c", "library", "input-method", "i18n", "text" },
	sources = {
		{
			url = "https://download.savannah.gnu.org/releases/m17n/m17n-lib-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gd",
					"zoi:@core/gettext",
					"zoi:@core/libthai",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libice:dev",
					"zoi:@core/xorg/libsm:dev",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxaw:dev",
					"zoi:@core/xorg/libxft:dev",
					"zoi:@core/xorg/libxmu:dev",
					"zoi:@core/xorg/libxrender:dev",
					"zoi:@core/xorg/libxt:dev",
					"zoi:@main/anthy-unicode:dev",
					"zoi:@main/libotf:dev",
					"zoi:@main/m17n-db",
					-- gdlib.pc requires these.
					"zoi:@core/libtiff:dev",
					"zoi:@core/libwebp:dev",
					"zoi:@core/xorg/libxpm:dev",
					"zoi:@main/libavif:dev",
					"zoi:@main/libheif:dev",
					"zoi:@main/libimagequant:dev",
					"zoi:@main/libraqm:dev",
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
					"zoi:@core/fribidi",
					"zoi:@core/gd",
					"zoi:@core/glibc",
					"zoi:@core/libthai",
					"zoi:@core/libxml2",
					"zoi:@core/xorg/libx11",
					"zoi:@core/xorg/libxaw",
					"zoi:@core/xorg/libxft",
					"zoi:@core/xorg/libxt",
					"zoi:@main/libotf",
					"zoi:@main/m17n-db",
				},
				optional = {
					"zoi:@main/anthy-unicode:the Anthy input module (ja-anthy)",
				},
			},
			dev = {
				required = {
					"zoi:@main/m17n-lib",
				},
			},
		},
	},
})

local src = "m17n-lib-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libm17n*.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-rpath" })
		-- Parallel builds are broken (Arch Linux builds with !makeflags).
		sh.run([[make -C "$SRC" -j1]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- One job, as the build.
	sh.run([[make -C "$SRC" -j1 install DESTDIR="$ROOT"]], { SRC = src })
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm "$ROOT"/usr/lib/m17n/1.0/libmimx-ispell.so
	]])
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
		-- The built library opens Vietnamese Telex from the database, and
		-- the staged modules and tools.
		main = [[
			test -e "$ROOT/usr/lib/libm17n.so.0"
			test -e "$ROOT/usr/lib/m17n/1.0/libm17n-X.so"
			test -e "$ROOT/usr/lib/m17n/1.0/libm17n-gd.so"
			readelf -d "$ROOT/usr/lib/m17n/1.0/libmimx-anthy.so" | grep -q 'libanthy-unicode'
			readelf -d "$ROOT/usr/lib/libm17n-gui.so.0" | grep -q 'libotf'
			cat > m17n-test.c <<'EOF'
#include <m17n.h>
#include <m17n-misc.h>
int main(void) {
	M17N_INIT();
	if (merror_code != MERROR_NONE) return 1;
	MInputMethod *im = minput_open_im(msymbol("vi"), msymbol("telex"), NULL);
	if (!im) return 2;
	minput_close_im(im);
	M17N_FINI();
	return 0;
}
EOF
			cc -o m17n-test m17n-test.c -I"$SRC/src" -L"$SRC/src/.libs" -lm17n -lm17n-core
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./m17n-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/m17n.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion m17n-shell)" = "$VER"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" m17n-gui
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
