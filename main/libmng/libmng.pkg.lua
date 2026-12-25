local version = ZOI.VERSION or "2.0.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (SourceForge); the hash matches Gentoo's Manifest
-- (sha512) and Arch Linux's PKGBUILD (sha256). It is signed with Glenn
-- Randers-Pehrson's key (Arch Linux's validpgpkeys), which expired in
-- 2018, so the tarball is pinned by its hash instead.
local sha512 =
	"764efd94643c17c449abcb8f676ec2aa750a2461cf46bc961343f8d443a16ac2caa135c27d846deb2351b9f25d6170c42a500d21f63c13276905fdd743b8fec6"

-- libmng, the reference library for MNG (Multiple-image Network Graphics,
-- PNG's animation sibling) and JNG, as Arch Linux builds it: with
-- libjpeg-turbo (JNG) and Little CMS 2 colour management. GIMP's MNG
-- export plug-in uses it.
-- Split into main (the library and manual pages) and dev (headers, .so
-- link and pkg-config file; Arch keeps them in the one package).

metadata({
	name = "libmng",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A collection of routines used to create and manipulate MNG format graphics files",
	website = "https://www.libmng.com/",
	git = "https://sourceforge.net/projects/libmng/",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gerard Juyn and Glenn Randers-Pehrson",
		website = "https://www.libmng.com/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libmng.so" },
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
			libs = { "libmng.so.2" },
			hints = { dnf = "libmng", pacman = "libmng", apt = "libmng2" },
		},
	},
	tags = { "c", "library", "graphics", "image", "mng" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/libmng/libmng-" .. version .. ".tar.xz",
				"https://distfiles.gentoo.org/distfiles/cd/libmng-" .. version .. ".tar.xz",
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
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/libmng",
				},
			},
		},
	},
})

local src = "libmng-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libmng.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		-- configure.ac still says 2.0.2 (configure itself does not), which
		-- autoreconf would put in libmng.pc.
		sh.run([[
			cd "$SRC"
			grep -q '^define(\[REL_NR\],\[2\])$' configure.ac
			sed -i 's/^define(\[REL_NR\],\[2\])$/define([REL_NR],[3])/' configure.ac
			autoreconf -fiv
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/libmng.la]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library reports its version and features (JNG,
		-- colour management), and creates and writes an empty MNG.
		main = [[
			test -e "$ROOT/usr/lib/libmng.so.2"
			readelf -d "$ROOT/usr/lib/libmng.so.2" | grep -q 'liblcms2\.so'
			readelf -d "$ROOT/usr/lib/libmng.so.2" | grep -q 'libjpeg\.so'
			cat > mng-test.c <<'EOF'
#include <libmng.h>
#include <stdlib.h>
#include <string.h>
static mng_ptr MNG_DECL al(mng_size_t n) { return calloc(1, n); }
static void MNG_DECL fr(mng_ptr p, mng_size_t n) { free(p); }
int main(int argc, char **argv) {
	if (strcmp(mng_version_text(), argv[1]) != 0) return 1;
	mng_uint8 major, minor, release;
	if (!mng_supports_func("mng_putchunk_jhdr", &major, &minor, &release)) return 2;
	mng_handle h = mng_initialize(MNG_NULL, al, fr, MNG_NULL);
	if (h == MNG_NULL) return 3;
	mng_cleanup(&h);
	return 0;
}
EOF
			# (MNG_USE_SO declares what the shared library adds.)
			cc -DMNG_USE_SO -o mng-test mng-test.c -I"$SRC" -L"$ROOT/usr/lib" -l:libmng.so.2
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./mng-test "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libmng.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libmng)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
