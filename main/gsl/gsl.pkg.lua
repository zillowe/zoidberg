local version = ZOI.VERSION or "2.9"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNU's release tarball; the hash matches Arch Linux's PKGBUILD (sha256;
-- Fedora and Gentoo are still on 2.8). The release is checked against
-- its signature, made with Patrick Alken's Ed25519 key (listed by Arch
-- Linux; his older RSA key, also listed, is bound only with SHA-1
-- self-signatures and signs nothing here).
local sha256 = "9af74cd9f2dde82f36eb9bab12b6c56e408f2f635f56e0b117cb29ba6dd1b31e"

-- The GNU Scientific Library, as Arch Linux builds it: GSL's own CBLAS
-- (libgslcblas) is not built; libgsl links the system CBLAS
-- (@main/lapack's cblas) and libgslcblas.so is a link to libcblas.so, so
-- programs that link -lgslcblas (as gsl.pc and gsl-config say) get it.
-- Upstream's test suite runs in test(), as Arch Linux's check().
--   main: libgsl, gsl-histogram and gsl-randist, the man and info pages
--   dev:  the headers, .so links, gsl-config, pkg-config file and m4 macro

metadata({
	name = "gsl",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The GNU Scientific Library (GSL), a numerical library for C and C++ programmers",
	website = "https://www.gnu.org/software/gsl/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "gsl-histogram", "gsl-randist" },
		dev = { "gsl-config" },
	},
	sub_provides = {
		main = { "libgsl.so" },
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
			libs = { "libgsl.so.28" },
			hints = { dnf = "gsl", pacman = "gsl", apt = "libgsl28" },
		},
		dev = {
			commands = { "gsl-config" },
			hints = { dnf = "gsl-devel", pacman = "gsl", apt = "libgsl-dev" },
		},
	},
	tags = { "c", "library", "math", "science", "gnu" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/gsl/gsl-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/gsl/gsl-" .. version .. ".tar.gz",
			},
			sha256 = sha256,
			sig = ".sig",
			keys = { "954F65899BD846A1FF4B45E595AB2E66D6E71E7D" }, -- Patrick Alken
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
					"zoi:@main/lapack:cblas",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/lapack:cblas",
				},
			},
			dev = {
				required = {
					"zoi:@main/gsl",
					"zoi:@main/lapack:cblas",
				},
			},
		},
	},
})

local src = "gsl-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libgsl.so",
	"usr/lib/libgslcblas.so",
	"usr/lib/pkgconfig",
	"usr/bin/gsl-config",
	"usr/share/aclocal",
	"usr/share/man/man1/gsl-config.1",
	"usr/share/man/man3",
}

function build()
	once.run("built", function()
		-- As Arch Linux: the programs do not link GSL's CBLAS, libgsl links
		-- the system's.
		sh.run(
			[[
			cd "$SRC"
			sed -e 's|cblas/libgslcblas.la||g' -i Makefile.*
			autoreconf -fiv
		]],
			{ SRC = src }
		)
		sh.run([[cd "$SRC" && LDFLAGS="$LDFLAGS -lcblas" ./configure --prefix=/usr]], { SRC = src })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		rm -f "$ROOT"/usr/lib/libgslcblas.* "$ROOT/usr/share/info/dir"
		find "$ROOT/usr/lib" -name '*.la' -delete
		ln -s libcblas.so "$ROOT/usr/lib/libgslcblas.so"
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
		-- Upstream's test suite, then the staged library and programs.
		main = [[
			make -C "$SRC" -j"$(nproc)" check
			test -e "$ROOT/usr/lib/libgsl.so.28"
			readelf -d "$ROOT/usr/lib/libgsl.so.28" | grep -q 'libcblas'
			test ! -e "$ROOT/usr/lib/libgslcblas.so.0"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/gsl-randist" 0 5 gaussian 1 | wc -l | grep -qx 5
		]],
		-- A program built with the staged headers evaluates a Bessel
		-- function, linked as gsl-config says.
		dev = [[
			test "$("$ROOT/usr/bin/gsl-config" --version)" = "$VER"
			test -L "$ROOT/usr/lib/libgslcblas.so"
			cat > gsl-test.c <<'C'
#include <gsl/gsl_sf_bessel.h>
#include <math.h>
int main(void)
{
	return fabs(gsl_sf_bessel_J0(5.0) + 0.1775967713143383) < 1e-12 ? 0 : 1;
}
C
			# The library itself is in :main: a whole copy to link with.
			all="$PWD/all"
			make -C "$SRC" DESTDIR="$all" install >/dev/null
			gcc -I"$ROOT/usr/include" gsl-test.c -o gsl-test -L"$all/usr/lib" -lgsl -lcblas -lm
			LD_LIBRARY_PATH="$all/usr/lib" ./gsl-test
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
