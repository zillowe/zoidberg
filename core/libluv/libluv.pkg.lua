local version = ZOI.VERSION or "1.53.0.1"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
local sha512 =
	"28885604d0be3567bdd49eae522a83d6b1b610e3880d5563211fa7f25cb30f111f7d15503a29bcba5868f287cdb2df28d1cfc31415dc0465249c4fdaa4f6dc91"
-- Upstream publishes no signatures. The release tarball (it bundles the
-- lua-compat-5.3 headers luv builds with) is pinned by hash, which matches
-- Arch Linux's PKGBUILD (sha256). Upstream versions are 1.53.0-1, written
-- 1.53.0.1 here as in Arch.
local upver = string.gsub(version, "%.(%d+)$", "-%1")

-- As Arch Linux's libluv. Arch's Lua module packages from the same source
-- (lua-luv, lua51-luv, ...) are not built. Upstream's tests need the Lua
-- module (Arch runs none); test() embeds the staged library in LuaJIT.

metadata({
	name = "libluv",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Bare libuv bindings for Lua",
	website = "https://github.com/luvit/luv",
	git = "https://github.com/luvit/luv",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Luvit Authors",
		website = "https://luvit.io/",
	},
	provides = { "libluv.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libluv.so.1" },
		hints = { dnf = "libluv", pacman = "libluv" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "lua", "libuv" },
	sources = {
		{
			url = "https://github.com/luvit/luv/releases/download/" .. upver .. "/luv-" .. upver .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/libuv",
					"zoi:@core/luajit",
					"zoi:@core/ninja",
					-- test() finds LuaJIT's flags with it
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/libuv",
			"zoi:@core/luajit",
		},
	},
})

local src = "luv-" .. upver

function build()
	-- Arch Linux's options: the shared library linked to the system libuv
	-- and LuaJIT.
	cmake.configure(src, "build", {
		"-DWITH_SHARED_LIBUV=ON",
		"-DLUA_BUILD_TYPE=System",
		"-DBUILD_MODULE=OFF",
		"-DBUILD_SHARED_LIBS=ON",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- A C program opens luv in a LuaJIT state; Lua code then runs a libuv
	-- timer through it.
	sh.run([[
		test -f "$ROOT/usr/include/luv/luv.h"
		w="$(mktemp -d "$PWD/luv-test.XXXXXX")"
		cd "$w"
		cat > t.c <<'C'
#include <stdio.h>
#include <lauxlib.h>
#include <lualib.h>
#include <luv/luv.h>
int main(void)
{
	lua_State *L = luaL_newstate();
	luaL_openlibs(L);
	luaopen_luv(L);
	lua_setglobal(L, "uv");
	const char *code =
		"local fired = false\n"
		"local t = uv.new_timer()\n"
		"t:start(10, 0, function() fired = true; t:close() end)\n"
		"uv.run()\n"
		"assert(fired)\n";
	if (luaL_dostring(L, code)) {
		fprintf(stderr, "%s\n", lua_tostring(L, -1));
		return 1;
	}
	lua_close(L);
	return 0;
}
C
		gcc t.c -o t -I"$ROOT/usr/include" $(pkg-config --cflags luajit) \
			-L"$ROOT/usr/lib" -lluv $(pkg-config --libs luajit) -luv
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
