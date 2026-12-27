local version = ZOI.VERSION or "5.1.16"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball with the data in it (the _dict tarball: the
-- py_stroke and py_table archives that Arch Linux adds as separate
-- sources, in modules/pinyinhelper/); the hash matches Fedora's sources
-- file (sha512), and the tarball is checked against its signature with
-- the key Arch Linux lists for the git tag it builds.
local sha512 =
	"4f71d5bc444928842e5bd82f81351e292e72ed9ba3172cc6426f8d8299af1ef2fad3bf82eb22c9cb7f95639afdc138fe19f728002dccb1e79294f60b5b4747e0"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }
-- The data archives the build reads (it would download them if they were
-- missing), as Arch Linux's PKGBUILD pins them.
local data_files = {
	"py_stroke-20250329.tar.gz",
	"py_table-20121124.tar.gz",
}

-- Fcitx 5's Chinese addons, as Arch Linux builds them: the Pinyin and
-- Shuangpin input methods and the table input methods (Wubi, Cangjie and
-- the others of @main/libime), on libime, with Pinyin's Lua extension
-- (@main/fcitx5/lua), cloud Pinyin (curl), the Pinyin helper (stroke and
-- Pinyin lookup), Chinese punctuation, full-width characters and
-- Simplified/Traditional conversion (OpenCC, @main/opencc), the Qt 6
-- Pinyin dictionary manager (with its built-in browser on Qt WebEngine,
-- for importing Sogou dictionaries) and custom phrase editor (on
-- @main/fcitx5/qt), and the scel2org5 tool. Upstream's tests run in
-- test(), as Arch Linux's check() runs them.
-- Split (Arch Linux ships one package):
--   main: the addons, their data, icons and the tool
--   gui:  the Qt 6 configuration plugins, which bring Qt WebEngine
--   dev:  the headers and CMake packages of the exported modules
-- main and gui install by default, as Arch Linux's single package does.

metadata({
	name = "chinese-addons",
	repo = "main/fcitx5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Addons related to Chinese, including IME previous bundled inside fcitx4",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5-chinese-addons",
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later AND Unicode-DFS-2016",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weng Xuetian and the fcitx contributors",
		website = "https://fcitx-im.org/",
	},
	sub_packages = { "main", "gui", "dev" },
	main_subs = { "main", "gui" },
	sub_bins = {
		main = { "scel2org5" },
		gui = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		gui = {},
		dev = {},
	},
	replaces = { "@main/fcitx5-chinese-addons<=5.1.16" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "scel2org5" },
			hints = {
				dnf = "fcitx5-chinese-addons",
				pacman = "fcitx5-chinese-addons",
				apt = "fcitx5-chinese-addons",
			},
		},
	},
	tags = { "c++", "input-method", "i18n", "chinese", "pinyin" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5-chinese-addons/fcitx5-chinese-addons-"
				.. version
				.. "_dict.tar.zst",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/nlohmann-json",
					"zoi:@core/pkgconf",
					"zoi:@main/boost:dev",
					"zoi:@main/fcitx5:dev",
					"zoi:@main/fcitx5/lua:dev",
					"zoi:@main/fcitx5/qt:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/webengine:dev",
					"zoi:@main/libime:dev",
					"zoi:@main/opencc:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/fcitx5",
					"zoi:@main/libime",
					"zoi:@main/opencc",
				},
				optional = {
					"zoi:@main/fcitx5/lua:Lua and imeapi support in Pinyin",
				},
			},
			gui = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/fcitx5",
					"zoi:@main/fcitx5/chinese-addons",
					"zoi:@main/fcitx5/qt",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/webengine",
					"zoi:@main/libime",
				},
			},
			dev = {
				required = {
					"zoi:@main/fcitx5:dev",
					"zoi:@main/fcitx5/chinese-addons",
				},
			},
		},
	},
})

local src = "fcitx5-chinese-addons-" .. version
local gui_files = {
	"usr/lib/fcitx5/qt6",
}
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
}

function prepare()
	once.run("prepared", function()
		-- The build must find the data it would otherwise download.
		for _, f in ipairs(data_files) do
			sh.run(
				[[test -s "$SRC/modules/pinyinhelper/$F" && grep -qF "${F%%-*}" "$SRC/modules/pinyinhelper/CMakeLists.txt"]],
				{ SRC = src, F = f }
			)
		end
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DENABLE_TEST=ON",
			"-DENABLE_OPENCC=ON",
			"-DENABLE_GUI=ON",
			"-DENABLE_BROWSER=ON",
			"-DENABLE_CLOUDPINYIN=ON",
			"-DENABLE_DATA=ON",
			"-DENABLE_TOOLS=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(gui_files)
		files.remove(dev_files)
	elseif sub == "gui" then
		files.keep(gui_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/COPYING.unicode")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged addons
		-- and data.
		main = [[
			ctest --test-dir build --output-on-failure
			for addon in pinyin table chttrans cloudpinyin fullwidth punctuation pinyinhelper; do
				test -s "$ROOT/usr/share/fcitx5/addon/$addon.conf"
				set -- "$ROOT"/usr/lib/fcitx5/*"$addon".so
				test -e "$1"
			done
			set -- "$ROOT"/usr/lib/fcitx5/*chttrans.so
			readelf -d "$1" | grep -q 'libopencc'
			set -- "$ROOT"/usr/lib/fcitx5/*cloudpinyin.so
			readelf -d "$1" | grep -q 'libcurl'
			test -s "$ROOT/usr/share/fcitx5/pinyinhelper/py_stroke.mb"
			test -s "$ROOT/usr/share/fcitx5/pinyinhelper/py_table.mb"
			test -s "$ROOT/usr/share/fcitx5/pinyin/chaizi.dict"
			test -s "$ROOT/usr/share/fcitx5/lua/imeapi/extensions/pinyin.lua"
			test -x "$ROOT/usr/bin/scel2org5"
		]],
		gui = [[
			readelf -d "$ROOT/usr/lib/fcitx5/qt6/libpinyindictmanager.so" | grep -q 'libQt6WebEngineWidgets'
			test -e "$ROOT/usr/lib/fcitx5/qt6/libcustomphraseeditor.so"
		]],
		dev = [[
			ls "$ROOT"/usr/lib/cmake/Fcitx5ModulePinyinHelper/*.cmake
			test -n "$(find "$ROOT/usr/include" -name pinyinhelper_public.h)"
		]],
	}
	sh.run(checks[sub])
	return true
end
