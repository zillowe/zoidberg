local version = ZOI.VERSION or "1.1.0"
local sha512 = "01b2a4ceb2d110e143603bc63c84a59736ea735dd0ed9866286ba115d41be48d09c9ff21c8e2327974d2296944f6508d50a5c3a18f26ac1d81b8b2fc41f61222"
-- Upstream publishes no signatures. Arch Linux (pkgbase lpeg) and Gentoo
-- build from LuaRocks source rocks, which wrap this same upstream tarball:
-- it is byte-identical to the one inside both Arch's rock (checked against
-- Arch's sha256) and Gentoo's rock (checked against its Manifest's sha512).

metadata({
	name = "lpeg",
	repo = "core/lua51",
	version = version,
	revision = "2",
	-- Moved from @core/lua51-lpeg.
	replaces = { "@core/lua51-lpeg<=1.1.0" },
	debug = { sub_package = true },
	description = "Parsing Expression Grammars For Lua 5.1",
	website = "https://www.inf.puc-rio.br/~roberto/lpeg/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Roberto Ierusalimschy",
		website = "https://www.inf.puc-rio.br/~roberto/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "lua", "parser" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- Lua 5.1 headers; the module has the Lua 5.1 ABI that
					-- LuaJIT loads.
					"zoi:@core/lua51",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://www.inf.puc-rio.br/~roberto/lpeg/lpeg-$VER.tar.gz" \
			-o "lpeg-$VER.tar.gz"
		echo "$SHA512  lpeg-$VER.tar.gz" | sha512sum -c -
		tar -xf "lpeg-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Arch Linux builds and installs the Lua 5.1 module with LuaRocks; this
	-- builds the same module with upstream's makefile (as Gentoo does) and
	-- installs it to the same paths, without the LuaRocks metadata
	-- (/usr/lib/luarocks), as Zoidberg has no LuaRocks for Lua 5.1.
	cmd(
		[[
		cd "lpeg-$VER"
		make linux LUADIR=/usr/include/lua5.1
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "lpeg-$VER"
		install -Dm755 lpeg.so "$ROOT/usr/lib/lua/5.1/lpeg.so"
		install -Dm644 re.lua "$ROOT/usr/share/lua/5.1/re.lua"
	]],
		opts
	)

	-- Upstream's tarball has no license file; this is Arch Linux's copy of
	-- the license from upstream's documentation.
	zlicense("${pkgluadir}/files/LICENSE-upstream", "LICENSE")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/lua/5.1/lpeg.so"
		test -e "$ROOT/usr/share/lua/5.1/re.lua"
	]],
		opts
	)
	return true
end
