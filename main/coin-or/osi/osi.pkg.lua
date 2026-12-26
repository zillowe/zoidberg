local version = ZOI.VERSION or "0.108.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, pinned by Fedora's sources file
-- (sha512). Arch Linux builds the same tag from git; upstream publishes
-- no signature.
local sha512 =
	"9f8f9da4d6e309530219d1b077a08d0f7e24f2bc36286667a412967f4f54d2df66b7dd7322328ed821ff1ab5211efc8eafaf29ef78293a7f8e6fab7cca09f870"

-- The solver-independent interface of COIN-OR (Clp, Cbc and Cgl use it),
-- as Arch Linux builds it: against the system's CoinUtils, dependency
-- linking, libtool linking --as-needed. Arch runs no tests (their
-- netlib models are not packaged); the staged library is checked.
--
-- main: libOsi, libOsiCommonTests
-- dev:  the headers, .so links and pkg-config files

metadata({
	name = "osi",
	repo = "main/coin-or",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "COIN-OR Open Solver Interface",
	website = "https://github.com/coin-or/Osi",
	git = "https://github.com/coin-or/Osi",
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
		main = { "libOsi.so", "libOsiCommonTests.so" },
		dev = {},
	},
	replaces = { "@main/coin-or-osi<=0.108.12" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libOsi.so.1" },
			hints = { dnf = "coin-or-Osi", pacman = "coin-or-osi", apt = "libosi1v5" },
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
			url = "https://github.com/coin-or/Osi/archive/releases/" .. version .. ".tar.gz",
			name = "Osi-releases-" .. version .. ".tar.gz",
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
					"zoi:@main/coin-or/coinutils:dev",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/coin-or/coinutils:dev",
					"zoi:@main/coin-or/osi",
				},
			},
		},
	},
})

local src = "Osi-releases-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libOsi.so",
	"usr/lib/libOsiCommonTests.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure --prefix=/usr --disable-static --enable-dependency-linking \
				--with-coinutils-lib="$(pkg-config --libs coinutils)" --with-coinutils-incdir=/usr/include/coin/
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

	zlicense(src .. "/Osi/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library (Arch Linux runs no tests).
		main = [[
			test -e "$ROOT/usr/lib/libOsi.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/coin/OsiSolverInterface.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion osi)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion osi-unittests)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
