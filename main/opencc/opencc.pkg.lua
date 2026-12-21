local version = ZOI.VERSION or "1.4.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the ver.<version> tag (upstream publishes no tarball
-- of its own); the hash matches Alpine Linux's APKBUILD (sha512).
-- Upstream signs nothing.
local sha512 =
	"974b4709a3d54335262c996f8654bd98b918d00d62aac46433da632bacee166943c695f8b1cb766ef90f824097759df09a8495f90bac06efa2d44ea07366d679"

-- OpenCC (Open Chinese Convert), conversion between Traditional and
-- Simplified Chinese with regional variants and phrases, as Arch Linux
-- builds it: the library, the opencc, opencc_dict and
-- opencc_phrase_extract tools, the conversion dictionaries and the API
-- documentation (Doxygen). Fcitx 5's Chinese addons
-- (@main/fcitx5-chinese-addons) convert with it.
-- Differences from Arch Linux:
--   * Marisa, RapidJSON and TCLAP are not packaged, so upstream's bundled
--     copies in deps/ are used (Arch removes them for its own packages);
--     Marisa builds as a static library linked into libopencc (and ships
--     in dev for the exported CMake targets), RapidJSON and TCLAP are
--     header-only and used at build time only. darts-clone is bundled in
--     Arch too. GoogleTest is the system's (@core/gtest).
--   * No Jieba segmentation plugin: cppjieba is not packaged.
--   * No Python module: Arch builds it with setup.py rewritten by sed,
--     and nothing in the desktop uses it.
-- Upstream's tests run in test(), as Arch Linux's check() runs them.
-- Split into main (the library, tools and dictionaries), dev (headers,
-- .so link, pkg-config file, CMake package and the bundled static Marisa)
-- and docs (the API documentation, Arch Linux's opencc-doc).

metadata({
	name = "opencc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for Open Chinese Convert",
	website = "https://github.com/BYVoid/OpenCC",
	git = "https://github.com/BYVoid/OpenCC",
	license = "Apache-2.0 AND BSD-2-Clause AND (BSD-2-Clause OR LGPL-2.1-or-later)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Carbo Kuo (BYVoid) and the OpenCC contributors",
		website = "https://opencc.byvoid.com/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "opencc", "opencc_dict", "opencc_phrase_extract" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libopencc.so" },
		dev = {},
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libopencc.so.1.4" },
			commands = { "opencc" },
			hints = { dnf = "opencc", pacman = "opencc", apt = "opencc" },
		},
	},
	tags = { "c++", "library", "i18n", "chinese" },
	sources = {
		{
			url = "https://github.com/BYVoid/OpenCC/archive/refs/tags/ver." .. version .. ".tar.gz",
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
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
					"zoi:@core/python",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/opencc",
				},
			},
			docs = {},
		},
	},
})

local src = "OpenCC-ver." .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libmarisa.a",
	"usr/lib/libopencc.so",
	"usr/lib/pkgconfig",
}
local docs_files = {
	"usr/share/doc",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_DOCUMENTATION=ON",
			"-DBUILD_PYTHON=OFF",
			"-DBUILD_OPENCC_JIEBA_PLUGIN=OFF",
			"-DENABLE_GTEST=ON",
			"-DUSE_SYSTEM_GTEST=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- The API documentation where documentation goes.
	sh.run([[
		install -d "$ROOT/usr/share/doc"
		mv "$ROOT/usr/share/opencc/doc" "$ROOT/usr/share/doc/opencc"
	]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/deps/darts-clone-0.32h/COPYING.md")
	zlicense(src .. "/deps/marisa-0.3.1/COPYING.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged tool
		-- converts Simplified to Traditional Chinese with the staged
		-- dictionaries.
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libopencc.so.1.4"
			out="$(printf '汉字' | LD_LIBRARY_PATH="$ROOT/usr/lib" \
				"$ROOT/usr/bin/opencc" -c "$ROOT/usr/share/opencc/s2t.json")"
			test "$out" = '漢字'
		]],
		dev = [[
			test -f "$ROOT/usr/include/opencc/opencc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion opencc)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/opencc/OpenCCConfig.cmake"
		]],
		docs = [[test -f "$ROOT/usr/share/doc/opencc/html/index.html"]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
