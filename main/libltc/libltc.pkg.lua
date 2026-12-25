local version = ZOI.VERSION or "1.3.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; matches Arch Linux's sha512sums (and Fedora's
-- sources file). Upstream publishes no signature.
local sha512 =
	"3b29b7da1ad9f85c62068b927abec9b3963a77558b46b3ee7681f360642570935becedcf95436574a8a7b456c7e0b414131571d71c6903139f9e7565968278a6"

-- As Arch Linux builds it: the build system regenerated, libltc, its
-- Doxygen HTML reference and upstream's tests. Split:
--   main: libltc.so.11 and the documentation files
--   dev:  the header, .so link, pkg-config file and manual page
--   docs: the HTML API reference

metadata({
	name = "libltc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Linear (longitudinal) timecode (LTC) encoding and decoding library",
	website = "https://x42.github.io/libltc/",
	git = "https://github.com/x42/libltc",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Robin Gareus",
		website = "https://x42.github.io/libltc/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libltc.so" },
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
			libs = { "libltc.so.11" },
			hints = { dnf = "libltc", pacman = "libltc", apt = "libltc11" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"timecode",
	},
	sources = {
		{
			url = "https://github.com/x42/libltc/releases/download/v" .. version .. "/libltc-" .. version .. ".tar.gz",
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
					"zoi:@core/doxygen",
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
					"zoi:@main/libltc",
				},
			},
			docs = {},
		},
	},
})

local src = "libltc-" .. version
local dev_files = { "usr/include", "usr/lib/libltc.so", "usr/lib/pkgconfig", "usr/share/man" }
local docs_files = { "usr/share/doc/libltc/html" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
		sh.run([[cd "$SRC" && doxygen]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	sh.run([[
		install -Dm644 "$SRC/AUTHORS" "$SRC/ChangeLog" "$SRC/README.md" -t "$ROOT/usr/share/doc/libltc/"
		install -Dm644 "$SRC"/doc/html/*.css "$SRC"/doc/html/*.html "$SRC"/doc/html/*.js "$SRC"/doc/html/*.png -t "$ROOT/usr/share/doc/libltc/html/"
	]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (an encode and decode round trip; serial, as Arch
		-- Linux runs them).
		main = [[
			make -C "$SRC" -j1 check
			test -e "$ROOT/usr/lib/libltc.so.11"
		]],
		dev = [[
			test -f "$ROOT/usr/include/ltc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion ltc)" = "$VER"
		]],
		docs = [[
			test -f "$ROOT/usr/share/doc/libltc/html/index.html"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
