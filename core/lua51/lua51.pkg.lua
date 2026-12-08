local version = ZOI.VERSION or "5.1.5"
-- Lua releases are not signed. The hash matches Arch Linux's PKGBUILD and
-- Alpine Linux's APKBUILD.
local sha512 = "0142fefcbd13afcd9b201403592aa60620011cc8e8559d4d2db2f92739d18186860989f48caa45830ff4f99bfc7483287fd3ff3a16d4dec928e2767ce4d542a9"

metadata({
	name = "lua51",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A powerful light-weight programming language designed for extending applications (version 5.1)",
	website = "https://www.lua.org/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lua.org, PUC-Rio",
		website = "https://www.lua.org/",
	},
	bins = { "lua5.1", "luac5.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "liblua.so.5.1", "liblua5.1.so.5.1" },
		hints = { pacman = "lua51" },
	},
	provides = { "liblua5.1.so" },
	tags = { "c", "runtime", "interpreter", "lua" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/readline",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/readline",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- Arch Linux's patches (a security fix, Arch's paths and a shared
	-- library, compiler flags), and its 5.1-suffixed names, so this Lua
	-- installs beside other versions.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://www.lua.org/ftp/lua-$VER.tar.gz" -o "lua-$VER.tar.gz"
		echo "$SHA512  lua-$VER.tar.gz" | sha512sum -c -
		tar -xf "lua-$VER.tar.gz"
		cd "lua-$VER"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -p1 -i "$p"
		done
		sed -e 's:llua:llua5.1:' -e 's:/include:/include/lua5.1:' -i etc/lua.pc
		sed -r -e '/^LUA_(SO|A|T)=/ s/lua/lua5.1/' -e '/^LUAC_T=/ s/luac/luac5.1/' -i src/Makefile
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "lua-$VER"
		# Arch Linux's patch takes CFLAGS from the environment, as makepkg
		# sets it; the shared library needs position-independent code.
		CFLAGS="-O2 -Wall -fPIC" make MYCFLAGS="-fPIC" linux
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "lua-$VER"
		make \
			TO_BIN='lua5.1 luac5.1' \
			TO_LIB="liblua5.1.so liblua5.1.so.5.1 liblua5.1.so.$VER" \
			INSTALL_DATA='cp -d' \
			INSTALL_TOP="$ROOT/usr" \
			INSTALL_INC="$ROOT/usr/include/lua5.1" \
			INSTALL_MAN="$ROOT/usr/share/man/man1" \
			install
		install -D -m644 etc/lua.pc "$ROOT/usr/lib/pkgconfig/lua51.pc"
		ln -sf lua51.pc "$ROOT/usr/lib/pkgconfig/lua5.1.pc"
		ln -sf lua51.pc "$ROOT/usr/lib/pkgconfig/lua-5.1.pc"
		install -d "$ROOT/usr/share/doc/lua51"
		install -m644 doc/*.gif doc/*.png doc/*.css doc/*.html "$ROOT/usr/share/doc/lua51"
		ln -s liblua5.1.so "$ROOT/usr/lib/liblua.so.5.1"
		ln -s liblua5.1.so "$ROOT/usr/lib/liblua.so.$VER"
		mv "$ROOT/usr/share/man/man1/lua.1" "$ROOT/usr/share/man/man1/lua5.1.1"
		mv "$ROOT/usr/share/man/man1/luac.1" "$ROOT/usr/share/man/man1/luac5.1.1"
	]],
		opts
	)
	zlicense("lua-" .. version .. "/COPYRIGHT")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/lua5.1" -e 'assert(_VERSION == "Lua 5.1")'
	]],
		opts
	)
	return true
end
