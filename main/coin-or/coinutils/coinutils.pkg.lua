local version = ZOI.VERSION or "2.11.13"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, pinned by Fedora's sources file
-- (sha512). Arch Linux builds the same tag from git; upstream publishes
-- no signature.
local sha512 =
	"4f31a22bb70c51d2a607dd685b9e804a5718d1ab67993dff86da25f4f6fe2e4173810522252703a439a0e1e7828b8ad42c5ca5ef97030d1760453f8f3155b7f5"

-- The utilities every COIN-OR solver builds on (sparse matrices, MPS
-- and LP file readers, presolve), as Arch Linux builds it: the reference
-- BLAS and LAPACK (@main/lapack), GLPK (@main/glpk) for the GMPL model
-- reader, dependency linking, upstream's tests (make test, with
-- @main/coin-or/data-sample's models).
--
-- main: libCoinUtils
-- dev:  the headers, .so links and pkg-config files

metadata({
	name = "coinutils",
	repo = "main/coin-or",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "COIN-OR collection of utility classes (sparse matrices, MPS/LP readers)",
	website = "https://github.com/coin-or/CoinUtils",
	git = "https://github.com/coin-or/CoinUtils",
	license = "EPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The COIN-OR Foundation",
		website = "https://www.coin-or.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libCoinUtils.so" },
		dev = {},
	},
	replaces = { "@main/coin-or-coinutils<=2.11.13" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libCoinUtils.so.3" },
			hints = { dnf = "coin-or-CoinUtils", pacman = "coin-or-coinutils", apt = "libcoinutils3v5" },
		},
	},
	tags = {
		"cpp",
		"library",
		"optimization",
		"coin-or",
	},
	sources = {
		{
			url = "https://github.com/coin-or/CoinUtils/archive/releases/" .. version .. ".tar.gz",
			name = "CoinUtils-releases-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/gcc:gcc-fortran",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@main/coin-or/data-sample",
					"zoi:@main/glpk:dev",
					"zoi:@main/lapack",
					"zoi:@main/lapack:blas",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgfortran",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
					"zoi:@main/glpk",
					"zoi:@main/lapack",
					"zoi:@main/lapack:blas",
				},
			},
			dev = {
				required = {
					"zoi:@main/coin-or/coinutils",
					"zoi:@main/glpk:dev",
				},
			},
		},
	},
})

local src = "CoinUtils-releases-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libCoinUtils.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--with-blas-lib=-lblas", "--with-lapack-lib=-llapack", "--with-glpk-lib=-lglpk", "--enable-dependency-linking" })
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

	zlicense(src .. "/CoinUtils/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make test, as Arch Linux's check()).
		main = [[
			make -C "$SRC" test
			test -e "$ROOT/usr/lib/libCoinUtils.so.3"
			readelf -d "$ROOT/usr/lib/libCoinUtils.so.3" | grep -q 'libglpk'
		]],
		dev = [[
			test -f "$ROOT/usr/include/coin/CoinPackedMatrix.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion coinutils)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
