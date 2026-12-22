local version = ZOI.VERSION or "7.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD (sha256) for GitHub's archive of
-- the tag. Upstream publishes no signature.
local sha256 = "e4cb1a0d9aebb129c9856ec75e3d98e675997e385cce4e0106ef8f68e09afaa3"
local tag = "libunibreak_" .. version:gsub("%.", "_")

-- As Arch Linux builds it (bootstrapped autotools, shared only), with
-- upstream's tests (the Unicode line, word and grapheme break data shipped
-- in the archive). core/libass links it.

metadata({
	name = "libunibreak",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Unicode line, word and grapheme breaking library",
	website = "https://github.com/adah1972/libunibreak",
	git = "https://github.com/adah1972/libunibreak",
	license = "Zlib",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Wu Yongwei and the libunibreak contributors",
		website = "https://github.com/adah1972/libunibreak",
	},
	-- main: libunibreak.so.7
	-- dev: the headers, libunibreak.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libunibreak.so" },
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
			libs = { "libunibreak.so.7" },
			hints = { dnf = "libunibreak", pacman = "libunibreak" },
		},
	},
	tags = { "c", "library", "text", "unicode" },
	sources = {
		{
			url = "https://github.com/adah1972/libunibreak/archive/" .. tag .. ".tar.gz",
			name = "libunibreak-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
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
					"zoi:@core/libunibreak",
				},
			},
		},
	},
})

local src = "libunibreak-" .. tag

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && ./bootstrap]], { SRC = src })
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libunibreak.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libunibreak.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENCE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libunibreak.so.7"
		]],
		dev = [[
			test -f "$ROOT/usr/include/linebreak.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libunibreak
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
