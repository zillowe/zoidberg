local version = ZOI.VERSION or "3.10"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitLab's archive of the tag; the hash matches Fedora's sources file
-- (SHA512). Arch Linux builds the git tag. Upstream signs nothing.
local sha512 =
	"fc2e26b700df84a8596b0c77703fc27f1b417d653901e5e1cea37674d45e55fd73f1a24c9de43f61eb55a146e7615a1df0beab506217435e13248fbfe3738102"

-- libcerf, complex error functions (Faddeeva, Dawson, Voigt), as Arch Linux
-- builds it: the C and C++ libraries, the manual pages and HTML pages (made
-- with Perl's pod2man and pod2html), with upstream's tests. Upstream's
-- default compiler options (-march=native -O3) are replaced with -Wall, as
-- Fedora does, so the build does not depend on the build machine's CPU.
-- main/gnuplot's special functions use it.
--   main: libcerf.so.3 and libcerfcpp.so.3
--   dev:  the header, .so links, pkg-config file, CMake package, manual
--         pages and HTML pages

metadata({
	name = "libcerf",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Self-contained numeric library that provides an efficient and accurate implementation of complex error functions",
	website = "https://jugit.fz-juelich.de/mlz/lib/cerf",
	git = "https://jugit.fz-juelich.de/mlz/lib/cerf",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Joachim Wuttke and Steven G. Johnson",
		website = "https://jugit.fz-juelich.de/mlz/lib/cerf",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libcerf.so", "libcerfcpp.so" },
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
			libs = { "libcerf.so.3" },
			hints = { dnf = "libcerf", pacman = "libcerf" },
		},
	},
	tags = { "c", "library", "math", "science" },
	sources = {
		{
			url = "https://jugit.fz-juelich.de/mlz/lib/cerf/-/archive/v" .. version .. "/cerf-v" .. version .. ".tar.gz",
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
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/libcerf",
				},
			},
		},
	},
})

local src = "cerf-v" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libcerf.so",
	"usr/lib/libcerfcpp.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/share/doc",
	"usr/share/man",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCERF_COMPILE_OPTIONS=-Wall",
		})
		-- Perl's pod2man and pod2html are in core_perl.
		sh.run([[PATH="$PATH:/usr/bin/core_perl" cmake --build build -j"$(nproc)"]])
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Fedora's check()), then the Voigt profile
		-- through the staged library.
		main = [[
			ctest --test-dir build --output-on-failure
			cat > t.c <<'EOF2'
#include <cerf.h>
#include <math.h>
int main(void) {
	/* voigt(0, 1, 0) is the Gaussian peak 1/sqrt(2 pi). */
	double v = voigt(0.0, 1.0, 0.0);
	return fabs(v - 0.3989422804014327) < 1e-12 ? 0 : 1;
}
EOF2
			cc t.c -o t -I"$SRC/lib" -L"$ROOT/usr/lib" -l:libcerf.so.3 -lm
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
			test -e "$ROOT/usr/lib/libcerfcpp.so.3"
		]],
		dev = [[
			test -f "$ROOT/usr/include/cerf.h"
			test -f "$ROOT/usr/share/doc/cerf/html/voigt.html"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libcerf
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
