local version = ZOI.VERSION or "1.8.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, pinned by FreeBSD's ports
-- distinfo (math/coinmp; sha256). Arch Linux builds the same tag from
-- git; Fedora and Alpine have no package; upstream publishes no
-- signature.
local sha256 = "ec03a5110d9d79da950669e3400f3b81c4391747b14821d8997f9f8755873150"

-- CoinMP, the C API over Clp, Cbc and Cgl that LibreOffice Calc's
-- "CoinMP linear solver" uses (--with-system-coinmp), as Arch Linux
-- builds it: against the system's Cbc, libstdc++ assertions off for its
-- out-of-bounds idioms (as Arch), upstream's tests (make test). Arch
-- removes a stray /build directory the install leaves; so does this.
--
-- main: libCoinMP
-- dev:  the headers, .so links and pkg-config files

metadata({
	name = "mp",
	repo = "main/coin-or",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "C API library for the COIN-OR CLP, CBC and CGL solvers",
	website = "https://github.com/coin-or/CoinMP",
	git = "https://github.com/coin-or/CoinMP",
	license = "CPL-1.0",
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
		main = { "libCoinMP.so" },
		dev = {},
	},
	replaces = { "@main/coin-or-mp<=1.8.4" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libCoinMP.so.1" },
			hints = { dnf = "coin-or-CoinMP", pacman = "coin-or-mp", apt = "libcoinmp1v5" },
		},
	},
	tags = {
		"c",
		"library",
		"optimization",
		"coin-or",
	},
	sources = {
		{
			url = "https://github.com/coin-or/CoinMP/archive/releases/" .. version .. ".tar.gz",
			name = "CoinMP-releases-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@main/coin-or/cbc:dev",
					"zoi:@main/coin-or/cgl:dev",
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
					"zoi:@main/coin-or/cbc",
					"zoi:@main/coin-or/cgl",
					"zoi:@main/coin-or/clp",
					"zoi:@main/coin-or/coinutils",
					"zoi:@main/coin-or/osi",
				},
			},
			dev = {
				required = {
					"zoi:@main/coin-or/mp",
				},
			},
		},
	},
})

local src = "CoinMP-releases-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libCoinMP.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			# The example's directory has DESTDIR in it already, so the example
			# landed in $ROOT/$ROOT. It belongs where the rules install to.
			sed -i -e 's|^addlibsdir = $(DESTDIR)|addlibsdir = |' \
				-e 's|(mkdir_p) "$(addlibsdir)"|(mkdir_p) "$(DESTDIR)$(addlibsdir)"|' \
				-e 's|> $(addlibsdir)/|> $(DESTDIR)$(addlibsdir)/|' CoinMP/Makefile.in
			export CXXFLAGS="${CXXFLAGS:-} -Wp,-U_GLIBCXX_ASSERTIONS"
			./configure --prefix=/usr --disable-static '--with-cbc-lib=-lCbcSolver -lCbc' --with-cbc-incdir=/usr/include/coin/
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	-- As Arch Linux: a stray directory the install leaves.
	sh.run([[rm -rf "$ROOT/build"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/CoinMP/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (make test, as Arch Linux's check()).
		main = [[
			make -C "$SRC" test
			test -e "$ROOT/usr/lib/libCoinMP.so.1"
			test -f "$ROOT/usr/share/coin/doc/CoinMP/example.c"
			# Nothing beside /usr (see build()).
			test "$(ls "$ROOT")" = usr
		]],
		dev = [[
			test -f "$ROOT/usr/include/coin/CoinMP.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion coinmp)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
