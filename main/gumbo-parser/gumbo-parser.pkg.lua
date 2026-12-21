local version = ZOI.VERSION or "0.14.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Codeberg's archive of the release tag; the hash matches Fedora's sources
-- file (SHA512). Arch Linux pins the same archive by BLAKE2b. Upstream
-- signs nothing.
local sha512 =
	"5567c933f6db70ceca01460ab1021845d874f452f01bf829166d85bcf5ba67a3c0c7d94595c471234552860175bad4347363c8c107c0d65c1372948e02b8faf1"

-- The shared library, with upstream's GoogleTest suite. Built with Meson,
-- which upstream recommends (its autotools build, which Arch Linux still
-- uses, is deprecated); the installed files are the same. litehtml (Qt
-- Assistant's help viewer) parses HTML with it.
--   main: libgumbo
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "gumbo-parser",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "HTML5 parsing library in pure C99",
	website = "https://codeberg.org/gumbo-parser/gumbo-parser",
	git = "https://codeberg.org/gumbo-parser/gumbo-parser",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Grigory Kirillov, Google and the Gumbo contributors",
		website = "https://codeberg.org/gumbo-parser/gumbo-parser",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libgumbo.so" },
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
			libs = { "libgumbo.so.4" },
			hints = { dnf = "gumbo-parser", pacman = "gumbo-parser", apt = "libgumbo3" },
		},
	},
	tags = { "c", "library", "html", "parser" },
	sources = {
		{
			url = "https://codeberg.org/grisha/gumbo-parser/archive/" .. version .. ".tar.gz",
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
					-- upstream's tests
					"zoi:@core/gtest:dev",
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
					"zoi:@main/gumbo-parser",
				},
			},
		},
	},
})

local src = "gumbo-parser"
local dev_files = { "usr/include", "usr/lib/libgumbo.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddefault_library=shared",
			"-Dtests=true",
			"-Dexamples=false",
			"-Dfuzz=false",
			"-Dpython=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/doc/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the staged library.
		main = [[
			meson test -C build --print-errorlogs --no-rebuild
			test -e "$ROOT/usr/lib/libgumbo.so.4"
			nm -D "$ROOT/usr/lib/libgumbo.so.4" | grep -q ' T gumbo_parse$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/gumbo.h"
			test -f "$ROOT/usr/include/tag_enum.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion gumbo)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
