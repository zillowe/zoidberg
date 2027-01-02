local version = ZOI.VERSION or "1.17.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, pinned by Fedora's sources file
-- (sha512). Arch Linux builds the same tag from git; upstream publishes
-- no signature.
local sha512 =
	"39c8804cbd88c4a137409cbd83f775a0a9d326f987ec98760aa98572e737cd46743c974103217b7941c2d57afb10d823ae1ebd864e7eb01df77bf3edd1e6803b"

-- The COIN-OR simplex and interior point LP solver, with the clp
-- command, as Arch Linux builds it (libtool linking --as-needed,
-- implicit function declarations tolerated in configure tests, as Arch),
-- with the CHOLMOD and AMD Cholesky factorizations from @main/suitesparse
-- for the interior point solver (and Arch's fix-build.patch for them,
-- patches/), and upstream's tests (make test). Left off: the AMPL
-- interface (coin-or-asl), which Zoidberg does not package.
--
-- main: libClp, libClpSolver, libOsiClp and the clp command
-- dev:  the headers, .so links and pkg-config files

metadata({
	name = "clp",
	repo = "main/coin-or",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "COIN-OR linear programming solver",
	website = "https://github.com/coin-or/Clp",
	git = "https://github.com/coin-or/Clp",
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
		main = { "clp" },
		dev = {},
	},
	sub_provides = {
		main = { "libClp.so", "libClpSolver.so", "libOsiClp.so" },
		dev = {},
	},
	replaces = { "@main/coin-or-clp<=1.17.11" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libClp.so.1" },
			commands = { "clp" },
			hints = { dnf = "coin-or-Clp", pacman = "coin-or-clp", apt = "coinor-clp" },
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
			url = "https://github.com/coin-or/Clp/archive/releases/" .. version .. ".tar.gz",
			name = "Clp-releases-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/coin-or/coinutils:dev",
					"zoi:@main/coin-or/data-sample",
					"zoi:@main/coin-or/osi:dev",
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
					"zoi:@main/coin-or/coinutils",
					"zoi:@main/coin-or/osi",
					"zoi:@main/suitesparse",
				},
			},
			dev = {
				required = {
					"zoi:@main/coin-or/clp",
					"zoi:@main/coin-or/coinutils:dev",
					"zoi:@main/coin-or/osi:dev",
				},
			},
		},
	},
})

local src = "Clp-releases-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libClp.so",
	"usr/lib/libClpSolver.so",
	"usr/lib/libOsiClp.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-fix-build-with-suitesparse.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			export CFLAGS="${CFLAGS:-} -Wno-implicit-function-declaration"
			./configure --prefix=/usr --disable-static \
				--with-cholmod-lib=-lcholmod --with-cholmod-incdir=/usr/include/suitesparse \
				--with-amd-lib=-lamd --with-amd-incdir=/usr/include/suitesparse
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

	zlicense(src .. "/Clp/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make test, as Arch Linux's check()), then the
		-- staged clp solving the exmip1 sample model.
		main = [[
			make -C "$SRC" test
			test -e "$ROOT/usr/lib/libClp.so.1"
			readelf -d "$ROOT/usr/lib/libClp.so.1" | grep -q 'libcholmod'
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			m="$(ls /usr/share/coin/Data/Sample/exmip1.mps* | head -n1)"
			"$ROOT/usr/bin/clp" "$m" -primalsimplex | grep -q "Optimal objective"
		]],
		dev = [[
			test -f "$ROOT/usr/include/coin/ClpSimplex.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion clp)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion osi-clp)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
