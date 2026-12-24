local version = ZOI.VERSION or "1.5.30"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge); the hash matches Fedora's
-- sources file (SHA512; the AUR's matio lists the SHA256 of the same
-- file). Arch Linux's libmatio builds the git tag. Upstream signs nothing.
local sha512 =
	"2d4481ca503e0ac17c445e08b1037f0885e5473ab214e85e234c380715b86d48639f306d788d248c714aaab996b5e79985faaeb7aa6a4de28d850d5039b6a534"

-- matio, the C library for MATLAB MAT files, as Arch Linux builds it (its
-- libmatio package): shared, zlib (compressed v5 files), with upstream's
-- test suite. Difference: HDF5 is not packaged, so MAT 7.3 files (HDF5
-- based) are not supported (--without-hdf5); version 4 and 5 files are.
-- libvips reads MAT files with it.
--   main: libmatio.so.14 and matdump
--   dev:  the headers, .so link, pkg-config file and API manual pages

metadata({
	name = "matio",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library for reading and writing MATLAB MAT files",
	website = "https://sourceforge.net/projects/matio/",
	git = "https://github.com/tbeu/matio",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christopher Hulbert and Tobias Beutel",
		website = "https://sourceforge.net/projects/matio/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "matdump" },
		dev = {},
	},
	sub_provides = {
		main = { "libmatio.so" },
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
			libs = { "libmatio.so.14" },
			hints = { dnf = "matio", pacman = "libmatio" },
		},
	},
	tags = { "c", "library", "science", "matlab" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/matio/matio/" .. version .. "/matio-" .. version .. ".tar.gz",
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
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/matio",
				},
			},
		},
	},
})

local src = "matio-" .. version
local dev_files = { "usr/include", "usr/lib/libmatio.so", "usr/lib/pkgconfig", "usr/share/man/man3" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--enable-shared",
			"--disable-static",
			"--with-zlib",
			"--without-hdf5",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete; rm -rf "$ROOT/usr/share/info/dir"]])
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
		-- Upstream's test suite, then a variable written and read back
		-- through the staged library.
		main = [[
			make -C "$SRC" check
			cat > t.c <<'EOF2'
#include <matio.h>
int main(void) {
	double d[] = { 1, 2, 3, 4 };
	size_t dims[2] = { 2, 2 };
	mat_t *m = Mat_CreateVer("t.mat", NULL, MAT_FT_MAT5);
	matvar_t *v = Mat_VarCreate("x", MAT_C_DOUBLE, MAT_T_DOUBLE, 2, dims, d, 0);
	Mat_VarWrite(m, v, MAT_COMPRESSION_ZLIB);
	Mat_VarFree(v);
	Mat_Close(m);
	m = Mat_Open("t.mat", MAT_ACC_RDONLY);
	v = Mat_VarRead(m, "x");
	int ok = v && ((double *)v->data)[3] == 4;
	Mat_VarFree(v);
	Mat_Close(m);
	return ok ? 0 : 1;
}
EOF2
			cc t.c -o t -I"$SRC/src" -L"$ROOT/usr/lib" -l:libmatio.so.14
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/matdump" -f whos t.mat | grep -q '^x '
			rm t.c t t.mat
		]],
		dev = [[
			test -f "$ROOT/usr/include/matio.h"
			grep -q "^Version: $VER" "$ROOT/usr/lib/pkgconfig/matio.pc"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
