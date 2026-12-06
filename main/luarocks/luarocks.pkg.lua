local version = ZOI.VERSION or "3.13.0"
local sha512 = "44381bb7fd3d474f92b0d2d0bf492246907f88ac6d5bdbb30b889222d755681777042195cfbfa136c068e05db78896760d5aea28c2f60a46d2f30c4c28ba704b"
-- Release signing key (Hisham Muhammad), as listed by Arch Linux. The hash
-- matches Arch's PKGBUILD (sha512).
local signing_key = "8460980B2B79786DE0C7FCC83FD8F43C2BB3C478"
-- The Lua version LuaRocks is built for: Zoidberg's core/lua.
local luaver = "5.5"

metadata({
	name = "luarocks",
	repo = "main",
	version = version,
	revision = "1",
	description = "Deployment and management system for Lua modules",
	website = "https://luarocks.org/",
	git = "https://github.com/luarocks/luarocks",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Hisham Muhammad and the LuaRocks contributors",
		website = "https://luarocks.org/",
	},
	bins = { "luarocks", "luarocks-admin" },
	-- Arch Linux splits the LuaRocks modules for Lua 5.5 into lua-luarocks;
	-- here they ship in this package.
	provides = { "lua-luarocks" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "luarocks" },
		hints = { dnf = "luarocks", pacman = "luarocks" },
	},
	backup = {
		"${usrroot}/etc/luarocks/config-5.5.lua",
	},
	tags = { "lua", "cli", "package-manager" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/curl",
					"zoi:@core/lua",
					"zoi:@core/make",
					"zoi:@main/unzip",
					"zoi:@main/zip",
				},
			},
		},
	},
	runtime = {
		required = {
			-- chmod, md5sum
			"zoi:@core/coreutils",
			-- downloads (curl or wget)
			"zoi:@core/curl",
			"zoi:@core/lua",
			-- unpacking and packing rocks (zip and unzip, or lua-zlib)
			"zoi:@main/unzip",
			"zoi:@main/zip",
		},
		optional = {
			"zoi:@core/git: for fetching sources from git repositories",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, LUAVER = luaver } }

function prepare()
	local tarball = "luarocks-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://luarocks.org/releases"
		curl -sSfL --retry 3 --retry-all-errors "$base/luarocks-$VER.tar.gz" -o "luarocks-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/luarocks-$VER.tar.gz.asc" -o "luarocks-$VER.tar.gz.asc"
		echo "$SHA512  luarocks-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- As Arch Linux: drop the stray second tag from the rockspec
	-- (https://github.com/luarocks/luarocks/issues/1851). Arch's sed matches
	-- "3.12.2" without the "v", so this matches the line as it is.
	cmd(
		[[
		tar -xf "luarocks-$VER.tar.gz"
		sed -i -e '/tag = "v3.12.2"/d' "luarocks-$VER/luarocks-$VER-1.rockspec"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD for the luarocks package, with
	-- the Lua version given explicitly. Arch also writes configs for Lua
	-- 5.1-5.4 and builds lua51/52/53/54-luarocks; Zoidberg has only Lua
	-- 5.5, so only its config is built.
	cmd(
		[[
		cd "luarocks-$VER"
		./configure --prefix=/usr --lua-version="$LUAVER"
		make ./build/luarocks ./build/luarocks-admin "./build/config-$LUAVER.lua"
	]],
		opts
	)
end

function package()
	-- With --prefix=/usr, configure puts the config in /etc/luarocks.
	cmd(
		[[
		files="$PKGLUADIR/files"
		install -Dm644 "$files/luarocks.bash" "$ROOT/usr/share/bash-completion/completions/luarocks"
		install -Dm644 "$files/luarocks.fish" "$ROOT/usr/share/fish/vendor_completions.d/luarocks.fish"
		install -Dm644 "$files/luarocks.zsh" "$ROOT/usr/share/zsh/site-functions/_luarocks"
		install -Dm644 "$files/luarocks-admin.bash" "$ROOT/usr/share/bash-completion/completions/luarocks-admin"
		install -Dm644 "$files/luarocks-admin.fish" "$ROOT/usr/share/fish/vendor_completions.d/luarocks-admin.fish"
		install -Dm644 "$files/luarocks-admin.zsh" "$ROOT/usr/share/zsh/site-functions/_luarocks-admin"

		make -C "luarocks-$VER" DESTDIR="$ROOT" install
	]],
		opts
	)
	-- Regenerates the system rocks manifest when Lua module packages
	-- change (Arch's luarocks-make-manifest-5.5.hook).
	zcp("${pkgluadir}/hooks/luarocks-manifest.hook.yaml", "${pkgstore}/hooks/luarocks-manifest.hook.yaml")

	zlicense("luarocks-" .. version .. "/COPYING")
end

-- As Arch Linux's luarocks.install: if LuaRocks is installed after Lua
-- module packages, the manifest hook has not run yet; build it once.
hooks({
	post_install = {
		[[
		if [ -d /usr/lib/luarocks/rocks-5.5 ]; then
			luarocks-admin --lua-version 5.5 make_manifest --local-tree /usr/lib/luarocks/rocks-5.5/
		fi
		]],
	},
})

function test()
	cmd(
		[[
		LUA_PATH="$ROOT/usr/share/lua/$LUAVER/?.lua;;" "$ROOT/usr/bin/luarocks" --version |
			head -n 1 | grep -q " $VER\$"
		test -e "$ROOT/etc/luarocks/config-$LUAVER.lua"
	]],
		opts
	)
	return true
end
