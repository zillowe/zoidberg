local version = ZOI.VERSION or "2.10.14"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, hashed from a download: no
-- distribution publishes a hash of it. Arch Linux builds the same tag from git; upstream publishes
-- no signature.
local sha512 =
	"9280a11371df370542a508f12f2fb3e6742b81f742a5ef48900608a8f0d212ec23a98ec4599b872fffb948773a868bc7d443626c3663cba901369c8fc780e9da"

-- The COIN-OR MIP solver, with the cbc command, as Arch Linux builds it:
-- the parallel (threaded) branch-and-cut, libtool linking --as-needed,
-- implicit function declarations tolerated in configure tests, upstream's
-- tests (make test), and symmetry detection with @main/nauty (Arch's
-- --with-nauty). Left off: the AMPL interface (coin-or-asl), which
-- Zoidberg does not package (optional).
--
-- main: libCbc, libCbcSolver, libOsiCbc and the cbc command
-- dev:  the headers, .so links and pkg-config files

metadata({
	name = "cbc",
	repo = "main/coin-or",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "COIN-OR branch-and-cut mixed integer programming solver",
	website = "https://github.com/coin-or/Cbc",
	git = "https://github.com/coin-or/Cbc",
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
		main = { "cbc" },
		dev = {},
	},
	sub_provides = {
		main = { "libCbc.so", "libCbcSolver.so", "libOsiCbc.so" },
		dev = {},
	},
	replaces = { "@main/coin-or-cbc<=2.10.13" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libCbc.so.3" },
			commands = { "cbc" },
			hints = { dnf = "coin-or-Cbc", pacman = "coin-or-cbc", apt = "coinor-cbc" },
		},
	},
	tags = {
		"cpp",
		"cli",
		"library",
		"optimization",
		"coin-or",
	},
	sources = {
		{
			url = "https://github.com/coin-or/Cbc/archive/releases/" .. version .. ".tar.gz",
			name = "Cbc-releases-" .. version .. ".tar.gz",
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
					"zoi:@main/coin-or/cgl:dev",
					"zoi:@main/coin-or/clp:dev",
					"zoi:@main/coin-or/coinutils:dev",
					"zoi:@main/coin-or/data-sample",
					"zoi:@main/coin-or/osi:dev",
					"zoi:@main/nauty:dev",
					-- clp.pc links CHOLMOD and AMD
					"zoi:@main/suitesparse:dev",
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
					"zoi:@main/coin-or/cgl",
					"zoi:@main/coin-or/clp",
					"zoi:@main/coin-or/coinutils",
					"zoi:@main/coin-or/osi",
					"zoi:@main/nauty",
				},
			},
			dev = {
				required = {
					"zoi:@main/coin-or/cbc",
					"zoi:@main/coin-or/cgl:dev",
					"zoi:@main/coin-or/clp:dev",
					"zoi:@main/coin-or/osi:dev",
					"zoi:@main/nauty:dev",
				},
			},
		},
	},
})

local src = "Cbc-releases-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libCbc.so",
	"usr/lib/libCbcSolver.so",
	"usr/lib/libOsiCbc.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			export CFLAGS="${CFLAGS:-} -Wno-implicit-function-declaration"
			./configure --prefix=/usr --disable-static --enable-cbc-parallel \
				--with-nauty-lib=-lnauty --with-nauty-incdir=/usr/include/nauty
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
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

	zlicense(src .. "/Cbc/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make test, as Arch Linux's check()), then the
		-- staged cbc solving the exmip1 sample model.
		main = [[
			make -C "$SRC" test
			test -e "$ROOT/usr/lib/libCbc.so.3"
			readelf -d "$ROOT/usr/lib/libCbc.so.3" | grep -q 'libnauty'
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			m="$(ls /usr/share/coin/Data/Sample/exmip1.mps* | head -n1)"
			"$ROOT/usr/bin/cbc" "$m" -solve -quit | grep -q "Optimal solution found"
		]],
		dev = [[
			test -f "$ROOT/usr/include/coin/CbcModel.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion cbc)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion osi-cbc)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
