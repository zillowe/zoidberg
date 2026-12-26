local version = ZOI.VERSION or "1.2.13"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, pinned by Gentoo's Manifest
-- (sci-libs/coinor-sample; sha512). Upstream publishes no signature.
local sha512 =
	"855cacd8d37b127fe53d78b688c77f70cafe0af45741eb7e0306e61cb29cb5f14c1cb484aa2d0b86c6e1944da5b2a2f59478c150395f51d7091c3ba2b8eff589"

-- COIN-OR's sample models (MPS and LP files), which the CoinUtils, Clp,
-- Cgl, Cbc and CoinMP test suites read, as Arch Linux's
-- coin-or-data-sample (a dependency of its coin-or-coinutils): installed
-- with upstream's configure into /usr/share/coin/Data/Sample, with the
-- coindatasample pkg-config file the solvers' configure scripts look for.
-- Data only.

metadata({
	name = "data-sample",
	repo = "main/coin-or",
	version = version,
	revision = "1",
	description = "COIN-OR sample models for the solvers' tests and examples",
	website = "https://github.com/coin-or-tools/Data-Sample",
	git = "https://github.com/coin-or-tools/Data-Sample",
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
	replaces = { "@main/coin-or-data-sample<=1.2.13" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "coin-or-Data-Sample", pacman = "coin-or-data-sample" },
	},
	tags = { "data", "optimization", "coin-or" },
	sources = {
		{
			url = "https://github.com/coin-or-tools/Data-Sample/archive/releases/" .. version .. ".tar.gz",
			name = "Data-Sample-releases-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
})

local src = "Data-Sample-releases-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	-- The release has no licence file.
end

function test()
	-- The models and the pkg-config file pointing at them.
	sh.run([[
		d="$ROOT/usr/share/coin/Data/Sample"
		ls "$d"/exmip1.mps* >/dev/null
		ls "$d"/p0033.mps* >/dev/null
		pc="$(find "$ROOT/usr" -name coindatasample.pc | head -n1)"
		test -n "$pc"
		grep -q 'Data/Sample' "$pc"
	]])
	return true
end
