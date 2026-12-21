local version = ZOI.VERSION or "5.4.9"
local sh = REQUIRE("sh")
-- Upstream publishes no signatures, only checksums on its download page.
-- The release is pinned by hash, which matches Alpine Linux's APKBUILD
-- (sha512); its sha256 matches Arch Linux's PKGBUILD and lua.org's page.
local sha512 =
	"b112bd3f0d47043568ef52928853ef692554378a5e368d420b589babf606a82ce05fca781f5401c3565171800b39322141ee500e53e813d1a4ccc5d3a05879b1"
local majorver = string.match(version, "^(%d+%.%d+)") or "5.4"

-- Lua 5.4, installed beside core/lua (5.5) as Arch Linux's lua54 is:
-- liblua5.4 and liblua++5.4 (built as C++, errors as C++ exceptions), the
-- lua5.4 and luac5.4 programs (with readline), headers in
-- /usr/include/lua5.4 and the lua54 pkg-config files. GNOME's Grilo
-- plugins (the Lua source factory) need the 5.4 API. Arch Linux's patches
-- and files (a shared liblua, /usr in the module paths, the pkg-config file
-- and the license text from the manual) are carried in patches/ and files/.

metadata({
	name = "lua54",
	repo = "main",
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
	bins = { "lua" .. majorver, "luac" .. majorver },
	provides = { "liblua5.4.so", "liblua++5.4.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "liblua5.4.so.5.4" },
		hints = { pacman = "lua54", dnf = "lua-libs", apt = "liblua5.4-0" },
	},
	tags = { "c", "runtime", "interpreter", "lua" },
	sources = {
		{
			url = "https://www.lua.org/ftp/lua-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "files/license-from-upstream" },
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
					"zoi:@core/readline",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/readline",
		},
	},
})

local env = { VER = version, MAJORVER = majorver }

function prepare()
	-- As Arch Linux's lua54: the libraries, programs and pkg-config file
	-- named after the version, so they install beside Lua 5.5.
	sh.run(
		[[
		patch -d "lua-$VER" -p1 -i "$PKGLUADIR/patches/liblua.so.patch"
		patch -d "lua-$VER" -p1 -i "$PKGLUADIR/patches/paths.patch"
		cp -r "lua-$VER" "lua++-$VER"
		sed "s/%VER%/$MAJORVER/g;s/%REL%/$VER/g" "$PKGLUADIR/files/lua.pc" > "lua-$VER/lua.pc"
		sed "s/%VER%/$MAJORVER/g;s/%REL%/$VER/g;s/-llua/-llua++/g" "$PKGLUADIR/files/lua.pc" > "lua++-$VER/lua.pc"
		for d in "lua-$VER" "lua++-$VER"; do
			sed -e "s:llua:llua$MAJORVER:" -e "s:/include:/include/lua$MAJORVER:" -i "$d/lua.pc"
			sed -r -e "/^LUA_(SO|A|T)=/ s/lua/lua$MAJORVER/" -e "/^LUAC_T=/ s/luac/luac$MAJORVER/" -i "$d/src/Makefile"
		done
	]],
		env
	)
end

function build()
	sh.run(
		[[
		cd "lua-$VER"
		make MYCFLAGS="${CFLAGS:-} -fPIC" MYLDFLAGS="${LDFLAGS:-}" linux-readline
		cd "../lua++-$VER"
		make MYCFLAGS="${CXXFLAGS:-} -fPIC" MYLDFLAGS="${LDFLAGS:-}" CC=g++ \
			LUA_A="liblua++$MAJORVER.a" LUA_SO="liblua++$MAJORVER.so" linux-readline
	]],
		env
	)
end

function package()
	-- The upstream Makefile has no DESTDIR; the staged prefix is passed
	-- instead, as Arch Linux does.
	sh.run(
		[[
		cd "lua-$VER"
		make \
			TO_BIN="lua$MAJORVER luac$MAJORVER" \
			TO_LIB="liblua$MAJORVER.so liblua$MAJORVER.so.$MAJORVER liblua$MAJORVER.so.$VER" \
			INSTALL_DATA='cp -d' \
			INSTALL_TOP="$ROOT/usr" \
			INSTALL_INC="$ROOT/usr/include/lua$MAJORVER" \
			INSTALL_MAN="$ROOT/usr/share/man/man1" \
			install
		install -Dm644 lua.pc "$ROOT/usr/lib/pkgconfig/lua54.pc"
		ln -sf lua54.pc "$ROOT/usr/lib/pkgconfig/lua$MAJORVER.pc"
		ln -sf lua54.pc "$ROOT/usr/lib/pkgconfig/lua-$MAJORVER.pc"
		install -d "$ROOT/usr/share/doc/lua54"
		install -m644 doc/*.png doc/*.css doc/*.html "$ROOT/usr/share/doc/lua54"
		ln -s "liblua$MAJORVER.so" "$ROOT/usr/lib/liblua.so.$MAJORVER"
		ln -s "liblua$MAJORVER.so" "$ROOT/usr/lib/liblua.so.$VER"

		cd "../lua++-$VER"
		make \
			TO_BIN="lua$MAJORVER luac$MAJORVER" \
			TO_LIB="liblua++$MAJORVER.so liblua++$MAJORVER.so.$MAJORVER liblua++$MAJORVER.so.$VER" \
			INSTALL_BIN=null INSTALL_INC=null INSTALL_MAN=../null \
			INSTALL_DATA='cp -d' \
			INSTALL_TOP="$ROOT/usr" \
			install
		install -Dm644 lua.pc "$ROOT/usr/lib/pkgconfig/lua++54.pc"
		ln -sf lua++54.pc "$ROOT/usr/lib/pkgconfig/lua++$MAJORVER.pc"
		ln -sf lua++54.pc "$ROOT/usr/lib/pkgconfig/lua++-$MAJORVER.pc"

		mv "$ROOT/usr/share/man/man1/lua.1" "$ROOT/usr/share/man/man1/lua$MAJORVER.1"
		mv "$ROOT/usr/share/man/man1/luac.1" "$ROOT/usr/share/man/man1/luac$MAJORVER.1"
		# Upstream's empty module directories (Arch Linux: !emptydirs).
		find "$ROOT/usr/share/lua" "$ROOT/usr/lib/lua" -depth -type d -empty -delete
	]],
		env
	)
	zlicense("license-from-upstream")
end

function test()
	-- The staged interpreter runs Lua 5.4 code, and a program built with
	-- the lua54 pkg-config file embeds the shared liblua5.4.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/lua$MAJORVER" -v | grep -q "Lua $VER"
		"$ROOT/usr/bin/lua$MAJORVER" -e 'local x <const> = 6 * 7; assert(x == 42); assert(_VERSION == "Lua 5.4")'
		test -f "$ROOT/usr/include/lua$MAJORVER/lua.h"
		grep -qx "Version: $VER" "$ROOT/usr/lib/pkgconfig/lua54.pc"
		cat > lua54-test.c <<'C'
#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>
int main(void)
{
	lua_State *L = luaL_newstate();
	luaL_openlibs(L);
	if (luaL_dostring(L, "return 6 * 7") || lua_tointeger(L, -1) != 42)
		return 1;
	lua_close(L);
	return 0;
}
C
		gcc lua54-test.c -o lua54-test \
			$(PKG_CONFIG_SYSROOT_DIR="$ROOT" pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --cflags --libs lua54)
		readelf -d lua54-test | grep -q 'liblua5.4.so'
		./lua54-test
	]],
		env
	)
	return true
end
