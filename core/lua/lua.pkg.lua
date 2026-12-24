local version = ZOI.VERSION or "5.5.1"
local sha512 = "1c8cb3d7194732d7685f80a30e0804cb24dc6aee1f8d1383bb9fd5d0699b84c70b823e686555dfa8fd61a32f32c0c687a8419ff4aa285f39d4f3bf3d5cd635c0"
-- Upstream publishes no signatures, only checksums on its download page.
-- The release is pinned by hash, which matches Arch Linux's PKGBUILD
-- (sha256).
-- Libraries, modules and links are named after the major version (5.5).
local majorver = string.match(version, "^(%d+%.%d+)") or "5.5"
local flatmajor = string.gsub(majorver, "%.", "")

metadata({
	name = "lua",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Powerful lightweight programming language designed for extending applications",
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
	bins = { "lua", "luac", "lua" .. majorver, "luac" .. majorver },
	provides = { "lua" .. flatmajor, "liblua.so", "liblua++.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "liblua++.so.5.5", "liblua.so.5.5" },
		hints = { pacman = "lua" },
	},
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
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- liblua++ is built with g++.
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			-- The interpreter loads libreadline.so with dlopen() for line
			-- editing, as in Arch Linux.
			"zoi:@core/readline",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, MAJORVER = majorver, FLATMAJOR = flatmajor },
}

function prepare()
	-- As Arch Linux: a shared liblua (liblua.so.patch), /usr in the module
	-- search paths next to /usr/local (paths.patch), and a second copy of
	-- the tree built as C++ (liblua++, errors as C++ exceptions).
	cmd(
		[[
		patch -d "lua-$VER" -p1 -i "$PKGLUADIR/patches/liblua.so.patch"
		patch -d "lua-$VER" -p1 -i "$PKGLUADIR/patches/paths.patch"
		cp -r "lua-$VER" "lua++-$VER"

		sed "s/%VER%/$MAJORVER/g;s/%REL%/$VER/g" "$PKGLUADIR/files/lua.pc" > "lua-$VER/lua.pc"
		sed "s/%VER%/$MAJORVER/g;s/%REL%/$VER/g;s/-llua/-llua++/g" "$PKGLUADIR/files/lua.pc" > "lua++-$VER/lua++.pc"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD.
	cmd(
		[[
		cd "lua-$VER"
		make MYCFLAGS="${CFLAGS:-} -fPIC" MYLDFLAGS="${LDFLAGS:-}" linux

		cd "../lua++-$VER"
		make MYCFLAGS="${CXXFLAGS:-} -fPIC" MYLDFLAGS="${LDFLAGS:-}" CC=g++ \
			LUA_A=liblua++.a LUA_SO=liblua++.so linux
	]],
		opts
	)
end

function package()
	-- The upstream Makefile installs under INSTALL_TOP and has no DESTDIR;
	-- the staged prefix is passed instead, as Arch Linux does.
	cmd(
		[[
		cd "lua-$VER"
		make \
			TO_LIB="liblua.so liblua.so.$MAJORVER liblua.so.$VER" \
			INSTALL_DATA='cp -d' \
			INSTALL_TOP="$ROOT/usr" \
			INSTALL_MAN="$ROOT/usr/share/man/man1" \
			install
		ln -sf /usr/bin/lua "$ROOT/usr/bin/lua$MAJORVER"
		ln -sf /usr/bin/luac "$ROOT/usr/bin/luac$MAJORVER"
		ln -sf "/usr/lib/liblua.so.$VER" "$ROOT/usr/lib/liblua$MAJORVER.so"

		install -Dm644 lua.pc "$ROOT/usr/lib/pkgconfig/lua$FLATMAJOR.pc"
		ln -sf "lua$FLATMAJOR.pc" "$ROOT/usr/lib/pkgconfig/lua.pc"
		ln -sf "lua$FLATMAJOR.pc" "$ROOT/usr/lib/pkgconfig/lua$MAJORVER.pc"
		ln -sf "lua$FLATMAJOR.pc" "$ROOT/usr/lib/pkgconfig/lua-$MAJORVER.pc"

		install -d "$ROOT/usr/share/doc/lua"
		install -m644 doc/*.png doc/*.css doc/*.html "$ROOT/usr/share/doc/lua"

		cd "../lua++-$VER"
		make \
			TO_LIB="liblua++.so liblua++.so.$MAJORVER liblua++.so.$VER" \
			INSTALL_BIN=null INSTALL_INC=null INSTALL_MAN=../null \
			INSTALL_DATA='cp -d' \
			INSTALL_TOP="$ROOT/usr" \
			install
		ln -sf "/usr/lib/liblua++.so.$VER" "$ROOT/usr/lib/liblua++$MAJORVER.so"

		install -Dm644 lua++.pc "$ROOT/usr/lib/pkgconfig/lua++$FLATMAJOR.pc"
		ln -sf "lua++$FLATMAJOR.pc" "$ROOT/usr/lib/pkgconfig/lua++.pc"
		ln -sf "lua++$FLATMAJOR.pc" "$ROOT/usr/lib/pkgconfig/lua++$MAJORVER.pc"
		ln -sf "lua++$FLATMAJOR.pc" "$ROOT/usr/lib/pkgconfig/lua++-$MAJORVER.pc"

		# Upstream's empty module directories (Arch Linux: !emptydirs).
		find "$ROOT/usr/share/lua" "$ROOT/usr/lib/lua" -depth -type d -empty -delete

		# Upstream ships its MIT license only inside lua.h (and the HTML
		# manual); this copies the notice out of the header.
		sed -n '/^\* Copyright (C)/,/SOFTWARE OR THE USE/p' ../"lua-$VER"/src/lua.h |
			sed 's/^\* \{0,1\}//' > ../"lua-$VER"/LICENSE
		test -s ../"lua-$VER"/LICENSE
	]],
		opts
	)

	zlicense("lua-" .. version .. "/LICENSE")
end

function test()
	-- The interpreter links liblua statically, so it runs from the staged
	-- root. A program built against the staged headers embeds the shared
	-- liblua, and again as C++ the shared liblua++ (whose errors are C++
	-- exceptions): Lua errors are caught by pcall and reported by
	-- luaL_dostring.
	cmd(
		[[
		trap 'echo "failed ($?): $BASH_COMMAND" >&2' ERR
		"$ROOT/usr/bin/lua" -v | grep -q "Lua $VER"
		"$ROOT/usr/bin/lua" -e 'assert(string.format("%d", 6 * 7) == "42"); assert(utf8.char(72, 105) == "Hi")'
		echo 'return 1 + 1' > lua-test.lua
		"$ROOT/usr/bin/luac" -o lua-test.luac lua-test.lua
		"$ROOT/usr/bin/lua" -e 'assert(dofile("lua-test.luac") == 2)'
		rm lua-test.lua lua-test.luac
		test -e "$ROOT/usr/lib/liblua.so.$VER"
		test -e "$ROOT/usr/lib/liblua++.so.$VER"
		grep -qx "R=$VER" "$ROOT/usr/lib/pkgconfig/lua$FLATMAJOR.pc"
		w="$(mktemp -d "$PWD/lua-test.XXXXXX")"
		cat > "$w/t.c" <<'C'
#include <string.h>
#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>
int main(void)
{
	lua_State *L = luaL_newstate();
	luaL_openlibs(L);
	if (luaL_dostring(L, "local ok, e = pcall(error, 'zoi', 0) return (ok and 'no' or e) .. 6 * 7"))
		return 1;
	if (strcmp(lua_tostring(L, -1), "zoi42"))
		return 2;
	if (luaL_dostring(L, "error('raised')") != LUA_ERRRUN)
		return 3;
	lua_close(L);
	return 0;
}
C
		gcc -I"$ROOT/usr/include" "$w/t.c" -o "$w/c" -L"$ROOT/usr/lib" -llua -lm
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/c"
		# liblua++'s symbols are C++ ones, so the same program is compiled
		# as C++ with the plain headers (not lua.hpp's extern "C").
		g++ -x c++ -I"$ROOT/usr/include" "$w/t.c" -o "$w/cxx" -L"$ROOT/usr/lib" -llua++ -lm
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/cxx"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
