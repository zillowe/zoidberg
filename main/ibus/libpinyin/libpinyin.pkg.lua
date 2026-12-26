local version = ZOI.VERSION or "1.16.6"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, the same file as on
-- SourceForge, with its generated configure script); the hash matches
-- Fedora's sources file (sha512). Upstream signs nothing (Arch Linux
-- builds the git tag).
local sha512 =
	"442b6294cca16e0c1ff4ace523bca235d051dbd2df62562343c37e59ba170dc522d305bdbb2e8cd0cbd7c12fb21e6a65e881876a5aac9afb0cf820df1294a955"

-- IBus's intelligent Pinyin and Zhuyin (Bopomofo) engines for Chinese, on
-- libpinyin (@main/libpinyin), as Arch Linux builds them: Boost's
-- signals, Simplified/Traditional conversion with OpenCC, the Lua
-- extension (on Lua 5.4, @main/lua54, as Arch Linux's lua: the API of
-- core/lua's 5.5 differs), the cloud candidates (libsoup 3 and json-glib;
-- off until enabled in the settings), the English and table input modes,
-- libnotify notifications, and the GTK 3 setup tool (Python,
-- PyGObject). The engines and setup tools go to /usr/lib/ibus, beside
-- IBus's own. Upstream's tests run in test(), as Arch Linux's check()
-- runs them. Fedora Workstation installs it by default (its
-- input-methods group).

metadata({
	name = "libpinyin",
	repo = "main/ibus",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Intelligent Pinyin engine based on libpinyin for IBus",
	website = "https://github.com/libpinyin/ibus-libpinyin",
	git = "https://github.com/libpinyin/ibus-libpinyin",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peng Wu, Peng Huang and the ibus-libpinyin contributors",
		website = "https://github.com/libpinyin/ibus-libpinyin",
	},
	replaces = { "@main/ibus-libpinyin<=1.16.6" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "ibus-libpinyin", pacman = "ibus-libpinyin", apt = "ibus-libpinyin" },
	},
	tags = { "c++", "input-method", "i18n", "chinese" },
	sources = {
		{
			url = "https://github.com/libpinyin/ibus-libpinyin/releases/download/v"
				.. version
				.. "/ibus-libpinyin-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sqlite",
					"zoi:@main/boost:dev",
					"zoi:@main/ibus:dev",
					"zoi:@main/ibus:libibus",
					"zoi:@main/libnotify:dev",
					"zoi:@main/libpinyin:dev",
					"zoi:@main/libsoup3:dev",
					"zoi:@main/lua54",
					"zoi:@main/opencc:dev",
					"zoi:@main/python/pygobject",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/json-glib",
			"zoi:@core/python",
			"zoi:@core/sqlite",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/ibus",
			"zoi:@main/ibus:libibus",
			"zoi:@main/libnotify",
			"zoi:@main/libpinyin",
			"zoi:@main/libsoup3",
			"zoi:@main/lua54",
			"zoi:@main/opencc",
			"zoi:@main/python/pygobject",
		},
	},
})

local src = "ibus-libpinyin-" .. version

function build()
	once.run("built", function()
		-- Lua 5.4 by name: configure would take core/lua's 5.5 as "lua".
		sh.run(
			[[
			cd "$SRC"
			./configure --prefix=/usr \
				--libexecdir=/usr/lib/ibus \
				--disable-static \
				--with-python=python3 \
				--enable-boost \
				--enable-opencc \
				--enable-cloud-input-mode \
				LUA_CFLAGS="$(pkg-config --cflags lua54)" \
				LUA_LIBS="$(pkg-config --libs lua54)"
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged engine,
	-- its component, databases and Lua extension.
	sh.run([[
		make -C "$SRC" check
		readelf -d "$ROOT/usr/lib/ibus/ibus-engine-libpinyin" | grep -q 'libpinyin\.so'
		readelf -d "$ROOT/usr/lib/ibus/ibus-engine-libpinyin" | grep -q 'liblua5\.4\.so'
		readelf -d "$ROOT/usr/lib/ibus/ibus-engine-libpinyin" | grep -q 'libopencc\.so'
		test -x "$ROOT/usr/lib/ibus/ibus-setup-libpinyin"
		grep -q '/usr/lib/ibus/ibus-engine-libpinyin' "$ROOT/usr/share/ibus/component/libpinyin.xml"
		test -s "$ROOT/usr/share/ibus-libpinyin/db/english.db"
		test -s "$ROOT/usr/share/ibus-libpinyin/db/table.db"
		test -s "$ROOT/usr/share/ibus-libpinyin/base.lua"
		test -f "$ROOT/usr/share/glib-2.0/schemas/com.github.libpinyin.ibus-libpinyin.gschema.xml"
	]], { SRC = src })
	return true
end
