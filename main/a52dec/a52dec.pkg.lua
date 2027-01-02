local version = ZOI.VERSION or "0.8.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball of the maintained fork (Adélie Linux); the hash
-- matches Alpine Linux's sha512sums. Arch Linux builds the same v0.8.0 git
-- tag. Upstream publishes no signature.
local sha512 =
	"579176caba705aa5ebdc86031aebc9922eedfe528e41b6e0c2d0b43514afac4bb8fb7e66fe0ecb39ea999d562aee9feae51d93f6b2265a1c99eac320a5d176ad"

-- As Arch Linux builds it: the build system regenerated, the shared
-- liba52, a52dec and extract_a52, and a52_internal.h installed with the
-- other headers (GStreamer and others include it). main has the library
-- and tools; dev the headers and .so link.

metadata({
	name = "a52dec",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library and tools for decoding ATSC A/52 (AC-3) audio streams",
	website = "https://git.adelielinux.org/community/a52dec/",
	git = "https://git.adelielinux.org/community/a52dec",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aaron Holtzman, Michel Lespinasse and the Adélie Linux maintainers",
		website = "https://git.adelielinux.org/community/a52dec/",
	},
	-- main: liba52.so.0, a52dec and extract_a52
	-- dev: the headers and liba52.so
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "a52dec", "extract_a52" },
		dev = {},
	},
	sub_provides = {
		main = { "liba52.so" },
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
			libs = { "liba52.so.0" },
			hints = { dnf = "a52dec", pacman = "a52dec", apt = "liba52-0.7.4" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"codec",
	},
	sources = {
		{
			url = "https://distfiles.adelielinux.org/source/a52dec/a52dec-" .. version .. ".tar.gz",
			sha512 = sha512,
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
					"zoi:@main/a52dec",
				},
			},
		},
	},
})

local src = "a52dec-" .. version
local dev_files = { "usr/include", "usr/lib/liba52.so" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--enable-shared",
			"--disable-static",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[install -Dm644 -t "$ROOT/usr/include/a52dec/" "$SRC/liba52/a52_internal.h"]], { SRC = src })
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's checks (symbol and decoder tests on the bundled
		-- streams), then the staged library and tools.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/liba52.so.0"
			test -x "$ROOT/usr/bin/a52dec"
			test -x "$ROOT/usr/bin/extract_a52"
		]],
		dev = [[
			test -f "$ROOT/usr/include/a52dec/a52.h"
			test -f "$ROOT/usr/include/a52dec/a52_internal.h"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
