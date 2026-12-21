local version = ZOI.VERSION or "5.1.5"
-- Lua releases are not signed. The hash matches Arch Linux's PKGBUILD and
-- Alpine Linux's APKBUILD.
local sha512 = "0142fefcbd13afcd9b201403592aa60620011cc8e8559d4d2db2f92739d18186860989f48caa45830ff4f99bfc7483287fd3ff3a16d4dec928e2767ce4d542a9"

metadata({
	name = "lua51",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = "https://www.lua.org/ftp/lua-" .. version .. ".tar.gz",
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
local opts = { check = true, env = { VER = version } }

function prepare()
	-- Arch Linux's patches (a security fix, Arch's paths and a shared
	-- library, compiler flags), and its 5.1-suffixed names, so this Lua
	-- installs beside other versions.
	cmd(
		[[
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
		# As Arch Linux: the build's flags through MYCFLAGS and MYLDFLAGS
		# (Arch's cflags patch keeps upstream's -O2 -Wall when CFLAGS is
		# unset); the shared library needs position-independent code.
		make MYCFLAGS="${CFLAGS:-} -fPIC" MYLDFLAGS="${LDFLAGS:-}" linux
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
	-- The staged interpreter and compiler, and a program embedding the
	-- shared liblua5.1 through its 5.1-suffixed headers and pkg-config
	-- file.
	cmd(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		L="$ROOT/usr/bin/lua5.1"
		"$L" -e 'assert(_VERSION == "Lua 5.1")'
		"$L" -v 2>&1 | grep -qF "Lua $VER"
		w="$(mktemp -d "$PWD/lua51-test.XXXXXX")"
		echo 'return string.rep("z", 3)' > "$w/t.lua"
		"$ROOT/usr/bin/luac5.1" -o "$w/t.luac" "$w/t.lua"
		"$L" -e "assert(dofile('$w/t.luac') == 'zzz')"
		grep -qx 'includedir=${prefix}/include/lua5.1' "$ROOT/usr/lib/pkgconfig/lua51.pc"
		grep -q -- '-llua5.1' "$ROOT/usr/lib/pkgconfig/lua51.pc"
		cat > "$w/t.c" <<'C'
#include <string.h>
#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>
int main(void)
{
	lua_State *L = luaL_newstate();
	luaL_openlibs(L);
	if (luaL_dostring(L, "return select(2, pcall(error, 'zoi', 0)) .. 6 * 7"))
		return 1;
	if (strcmp(lua_tostring(L, -1), "zoi42"))
		return 2;
	lua_close(L);
	return 0;
}
C
		gcc -I"$ROOT/usr/include/lua5.1" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -llua5.1 -lm
		"$w/t"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
