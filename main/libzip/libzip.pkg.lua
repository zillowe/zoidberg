local version = ZOI.VERSION or "1.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Alpine Linux's sha512sums (SHA512). Upstream signs nothing.
local sha512 =
	"acc848242e8c0fc85c7e7984f633d898443156024cb67ee4facb657c80dd397b01326e5c32bc3955eba7ffcecdc39bebabfd27ea2d38e80603dae15581cf00e1"

-- As Arch Linux builds it: shared, with bzip2, xz, zstd and GnuTLS (Nettle)
-- for encrypted archives, and the zipcmp, zipmerge and ziptool tools.
-- Upstream's regression tests run with nihtest (@main/python/nihtest;
-- Arch Linux runs none), then an archive is written and read back with the
-- staged ziptool. ebook-tools (@main/ebook-tools) and KDE's
-- archive tools link it.
--   main: libzip, the tools and their manual pages
--   dev:  headers, the .so link, the pkg-config file, the CMake package and
--         the library's manual pages

metadata({
	name = "libzip",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "C library for reading, creating, and modifying zip archives",
	website = "https://libzip.org",
	git = "https://github.com/nih-at/libzip",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dieter Baron and Thomas Klausner",
		website = "https://libzip.org",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "zipcmp", "zipmerge", "ziptool" },
		dev = {},
	},
	sub_provides = {
		main = { "libzip.so" },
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
			libs = { "libzip.so.5" },
			hints = { dnf = "libzip", pacman = "libzip", apt = "libzip5" },
		},
	},
	tags = { "c", "library", "zip", "archive", "compression" },
	sources = {
		{
			url = "https://libzip.org/download/libzip-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/nettle",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					-- the regression tests
					"zoi:@main/python/nihtest",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/nettle",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			dev = {
				required = {
					"zoi:@main/libzip",
				},
			},
		},
	},
})

local src = "libzip-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libzip.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
	"usr/share/man/man3",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_EXAMPLES=OFF",
			"-DBUILD_REGRESS=ON",
			-- CMake takes OpenSSL before GnuTLS when it finds both.
			"-DENABLE_OPENSSL=OFF",
			"-Wno-dev",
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's regression tests; then an archive written with the
		-- staged ziptool reads back, and zipcmp finds it equal to itself.
		main = [[
			ctest --test-dir build --output-on-failure --parallel "$(nproc)"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libzip.so.5"
			readelf -d "$ROOT/usr/lib/libzip.so.5" | grep -q 'libgnutls'
			readelf -d "$ROOT/usr/lib/libzip.so.5" | grep -q 'libzstd'
			w="$(mktemp -d "$PWD/libzip-test.XXXXXX")"
			"$ROOT/usr/bin/ziptool" -n "$w/t.zip" add hello.txt "zoi-42"
			test "$("$ROOT/usr/bin/ziptool" "$w/t.zip" cat 0)" = zoi-42
			"$ROOT/usr/bin/zipcmp" "$w/t.zip" "$w/t.zip"
			rm -rf "$w"
			ls "$ROOT"/usr/share/man/man1/zipcmp.1* >/dev/null
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/zip.h"
			test -f "$ROOT/usr/include/zipconf.h"
			test -f "$ROOT/usr/lib/cmake/libzip/libzip-config.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libzip)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
