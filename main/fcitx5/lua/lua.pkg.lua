local version = ZOI.VERSION or "5.0.18"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the key
-- Arch Linux lists for the git tag it builds.
local sha512 =
	"07fc4f3dc84cc9cea332308f0cb7a5562f023db80f981c21c7939c03e193523cf58200904ec03e0d12be17030bb8807d342a4bae800e328c4be3e1e3b6e983e6"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }

-- Lua support for Fcitx 5, as Arch Linux builds it: the Lua addon loader
-- (which loads Lua (@core/lua) with dlopen, as upstream's default) and
-- the imeapi addon, Fcitx 4's Lua API for extensions, which Pinyin in
-- @main/fcitx5/chinese-addons uses. Upstream's tests run in test(), as
-- Arch Linux's check() runs them.
-- Split into main (the addons) and dev (the loader's header and CMake
-- package, which fcitx5-chinese-addons builds against; Arch keeps them
-- in the one package).

metadata({
	name = "lua",
	repo = "main/fcitx5",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lua support for Fcitx 5",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/fcitx5-lua",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Weng Xuetian and the fcitx contributors",
		website = "https://fcitx-im.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		dev = {},
	},
	replaces = { "@main/fcitx5-lua<=5.0.18" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "fcitx5-lua", pacman = "fcitx5-lua", apt = "fcitx5-module-lua" },
		},
	},
	tags = { "c++", "lua", "input-method", "i18n" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/fcitx5-lua/fcitx5-lua-" .. version .. ".tar.zst",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/lua",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/fcitx5:dev",
					"zoi:@main/kde/extra-cmake-modules",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					-- dlopen()ed by the addon loader.
					"zoi:@core/lua",
					"zoi:@main/fcitx5",
				},
			},
			dev = {
				required = {
					"zoi:@main/fcitx5:dev",
					"zoi:@main/fcitx5/lua",
				},
			},
		},
	},
})

local src = "fcitx5-lua-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DUSE_DLOPEN=ON", "-DENABLE_TEST=ON" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged addons;
		-- the loader names the versioned Lua library it opens.
		main = [[
			ctest --test-dir build --output-on-failure
			set -- "$ROOT"/usr/lib/fcitx5/*luaaddonloader.so
			strings "$1" | grep -q 'liblua\.so\.'
			test -s "$ROOT/usr/share/fcitx5/addon/luaaddonloader.conf"
			test -s "$ROOT/usr/share/fcitx5/addon/imeapi.conf"
			test -s "$ROOT/usr/share/fcitx5/lua/imeapi/imeapi.lua"
		]],
		dev = [[
			ls "$ROOT"/usr/lib/cmake/Fcitx5ModuleLuaAddonLoader/*.cmake
			test -n "$(find "$ROOT/usr/include" -name luaaddon_public.h)"
		]],
	}
	sh.run(checks[sub])
	return true
end
