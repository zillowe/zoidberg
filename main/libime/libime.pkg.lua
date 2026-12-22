local version = ZOI.VERSION or "1.1.18"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball with the data in it (the _dict tarball: the
-- language model, Pinyin dictionary and table archives that Arch Linux
-- adds as separate sources, in data/, and the KenLM sources of the
-- submodule); the hash matches Fedora's sources file (sha512), and the
-- tarball is checked against its signature with the key Arch Linux lists
-- for the git tag it builds.
local sha512 =
	"3960ec541788ad3b090cc162d2429c5e918f54dac3f63b59850bd068a9022279ed67ffc980b1ef657985407c13c05408232e3c237a6189cde912035d51584985"
-- Weng Xuetian, who signs fcitx releases (listed by Arch Linux).
local signing_keys = { "2CC8A0609AD2A479C65B6D5C8E8B898CBF2412F9" }
-- The data archives the build reads from data/ (it would download them
-- if they were missing), as Arch Linux's PKGBUILD pins them.
local data_files = {
	"lm_sc.arpa-20260629.tar.zst",
	"dict-20260907.tar.zst",
	"table-20240108.tar.zst",
}

-- libime, the library Fcitx 5's Chinese input methods are built on (the
-- Pinyin and table engines, with KenLM's language model), as Arch Linux
-- builds it: the libraries, the tools that build its dictionaries and
-- models, and the data built from upstream's published sources (the
-- Simplified Chinese language model and its prediction data, the Pinyin
-- dictionaries and the Wubi, Zhengma, Cangjie and other tables). KenLM
-- is the copy upstream ships as a submodule (it is not packaged on its
-- own anywhere). @main/fcitx5-chinese-addons uses it. Upstream's tests
-- run in test(), as Arch Linux's check() runs them.
-- Split into main (the libraries, tools and data) and dev (headers, .so
-- links and CMake packages; Arch keeps them in the one package).

metadata({
	name = "libime",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library to support generic input method implementation",
	website = "https://fcitx-im.org/",
	git = "https://github.com/fcitx/libime",
	license = "LGPL-2.1-or-later AND BSD-3-Clause AND MIT",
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
		main = {
			"libime_history",
			"libime_migrate_fcitx4_pinyin",
			"libime_migrate_fcitx4_table",
			"libime_pinyindict",
			"libime_prediction",
			"libime_slm_build_binary",
			"libime_tabledict",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libIMECore.so", "libIMEPinyin.so", "libIMETable.so" },
		dev = {},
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
			libs = { "libIMECore.so.0" },
			hints = { dnf = "libime", pacman = "libime", apt = "libime-bin" },
		},
	},
	tags = { "c++", "library", "input-method", "i18n", "chinese" },
	sources = {
		{
			url = "https://download.fcitx-im.org/fcitx5/libime/libime-" .. version .. "_dict.tar.zst",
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
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/zstd",
					"zoi:@main/boost:dev",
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
					"zoi:@core/zstd",
					"zoi:@main/boost",
					"zoi:@main/fcitx5",
				},
			},
			dev = {
				required = {
					"zoi:@main/boost:dev",
					"zoi:@main/fcitx5:dev",
					"zoi:@main/libime",
				},
			},
		},
	},
})

local src = "libime-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libIME*.so",
}
local kenlm = src .. "/src/libime/core/kenlm"

function prepare()
	once.run("prepared", function()
		-- The build must find the data it would otherwise download.
		for _, f in ipairs(data_files) do
			sh.run([[test -s "$SRC/data/$F" && grep -qF "$F" "$SRC/data/CMakeLists.txt"]], { SRC = src, F = f })
		end
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-DENABLE_TEST=ON", "-DENABLE_DOC=OFF" })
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

	-- KenLM's licenses, with the notices of the two files under their own
	-- terms, as Arch Linux extracts them.
	sh.run(
		[[
		sed -n '6,33p' "$KENLM/util/string_piece.hh" > LICENSE.string_piece
		sed -n '13,44p' "$KENLM/util/integer_to_string.cc" > LICENSE.integer_to_string
	]],
		{ KENLM = kenlm }
	)
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(kenlm .. "/LICENSE")
	zlicense(kenlm .. "/util/double-conversion/LICENSE")
	zlicense("LICENSE.string_piece")
	zlicense("LICENSE.integer_to_string")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged data
		-- and tools.
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libIMEPinyin.so.0"
			test -s "$ROOT/usr/lib/libime/zh_CN.lm"
			test -s "$ROOT/usr/lib/libime/zh_CN.lm.predict"
			test -s "$ROOT/usr/share/libime/sc.dict"
			test -s "$ROOT/usr/share/libime/extb.dict"
			test -s "$ROOT/usr/share/libime/wbx.main.dict"
			test -x "$ROOT/usr/bin/libime_pinyindict"
		]],
		dev = [[
			test -d "$ROOT/usr/include/LibIME"
			ls "$ROOT"/usr/lib/cmake/LibIMEPinyin/*.cmake
			ls "$ROOT"/usr/lib/cmake/LibIMETable/*.cmake
		]],
	}
	sh.run(checks[sub])
	return true
end
