local version = ZOI.VERSION or "0.60.11"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, hashed from a download: no
-- distribution publishes a hash of it. Arch Linux builds the same tag from git; upstream publishes
-- no signature.
local sha512 =
	"71451f56e4a865ade7d5d292265779c6e04001162f7f51e789c1018842a887369e267c453781820388dbd414faa958772ed772e228913c13b9e60fad99ef3d7a"

-- The cutting plane generators of COIN-OR's branch-and-cut (Cbc), as
-- Arch Linux builds it: libtool linking --as-needed, upstream's tests
-- (make test, with Clp as the LP solver).
--
-- main: libCgl
-- dev:  the headers, .so links and pkg-config files

metadata({
	name = "cgl",
	repo = "main/coin-or",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "COIN-OR Cut Generation Library",
	website = "https://github.com/coin-or/Cgl",
	git = "https://github.com/coin-or/Cgl",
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
		main = { "libCgl.so" },
		dev = {},
	},
	replaces = { "@main/coin-or-cgl<=0.60.10" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libCgl.so.1" },
			hints = { dnf = "coin-or-Cgl", pacman = "coin-or-cgl", apt = "libcgl1" },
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
			url = "https://github.com/coin-or/Cgl/archive/releases/" .. version .. ".tar.gz",
			name = "Cgl-releases-" .. version .. ".tar.gz",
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
					"zoi:@main/coin-or/clp:dev",
					"zoi:@main/coin-or/coinutils:dev",
					"zoi:@main/coin-or/data-sample",
					"zoi:@main/coin-or/osi:dev",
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
					"zoi:@main/coin-or/clp",
					"zoi:@main/coin-or/coinutils",
					"zoi:@main/coin-or/osi",
				},
			},
			dev = {
				required = {
					"zoi:@main/coin-or/cgl",
					"zoi:@main/coin-or/clp:dev",
					"zoi:@main/coin-or/osi:dev",
				},
			},
		},
	},
})

local src = "Cgl-releases-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libCgl.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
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

	zlicense(src .. "/Cgl/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make test, as Arch Linux's check()).
		main = [[
			make -C "$SRC" test
			test -e "$ROOT/usr/lib/libCgl.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/coin/CglCutGenerator.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion cgl)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
