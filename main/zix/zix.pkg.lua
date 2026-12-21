local version = ZOI.VERSION or "0.8.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"0a6f4044b58013e00da97b6767d33bcb75e530a1337e70112a2e4c8e51433bf65518a7c01cb401575aec71e5b767758e1c04e895eec95cb71fcb767d3a1fdb82"
-- David Robillard, who signs his releases (listed by Arch Linux).
local signing_keys = {
	"907D226E7E13FA337F014A083672782A9BF368F3",
}

-- As Arch Linux builds it, with the headers and pkg-config file in dev. Not
-- built: the API documentation (Arch's zix-docs), which needs Sphinx with the
-- LV2 theme and sphinxygen, none packaged, and the benchmarks (Boost and GLib,
-- which Arch does not build either).

metadata({
	name = "zix",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lightweight C99 portability and data structure library",
	website = "https://gitlab.com/drobilla/zix",
	git = "https://gitlab.com/drobilla/zix",
	license = "0BSD OR ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Robillard",
		website = "https://drobilla.net/",
	},
	-- main: libzix-0.so.0
	-- dev: its headers, libzix-0.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libzix-0.so" },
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
			libs = { "libzix-0.so.0" },
			hints = { dnf = "zix", pacman = "zix", apt = "libzix-0-0" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"lv2",
	},
	sources = {
		{
			url = "https://download.drobilla.net/zix-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/zix",
				},
			},
		},
	},
})

local src = "zix-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dbenchmarks=disabled",
			"-Ddocs=disabled",
			"-Dhtml=disabled",
			"-Dsinglehtml=disabled",
			"-Dwin_wchar=disabled",
			"-Dtests=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libzix-0.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libzix-0.so.*" })
	end

	zlicense(src .. "/LICENSES/0BSD.txt")
	zlicense(src .. "/LICENSES/ISC.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged library.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libzix-0.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/zix-0/zix/zix.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion zix-0)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
