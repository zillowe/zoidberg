local version = ZOI.VERSION or "6.1.3"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's release
-- tarball, which is not signed.
local sha512 =
	"fb1d6319694745e8cdac7c57e96bd3a87dbfd978f2bfd00e826742db53398011c43f9a6e7f4375b0e77b162358ddfa14d85bce652680fb5967b72c46775c0edb"

-- As Arch Linux builds it (upstream's Makefile, _FORTIFY_SOURCE=2, the
-- manual pages from DocBook with xmlto), with upstream's tests. The static
-- library is dropped. Split as Alpine Linux splits it:
--   main:  libgif.so.7
--   dev:   the header, libgif.so and giflib(7)
--   utils: gifbuild, giftext, giftool and the other tools, manual pages
-- core/libwebp (gif2webp) and core/libjxl link it.

metadata({
	name = "giflib",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for reading and writing GIF images",
	website = "https://giflib.sourceforge.net/",
	git = "https://git.code.sf.net/p/giflib/code",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eric S. Raymond and the giflib contributors",
		website = "https://giflib.sourceforge.net/",
	},
	sub_packages = { "main", "dev", "utils" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		utils = { "gifbuild", "gifclrmp", "giffix", "giftext", "giftool" },
	},
	sub_provides = {
		main = { "libgif.so" },
		dev = {},
		utils = {},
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
			libs = { "libgif.so.7" },
			hints = { dnf = "giflib", pacman = "giflib", apt = "libgif7" },
		},
		utils = {
			commands = { "giftext" },
			hints = { dnf = "giflib-utils", pacman = "giflib", apt = "giflib-tools" },
		},
	},
	tags = { "c", "library", "cli", "graphics", "image", "gif" },
	sources = {
		{
			-- SourceForge gives CI another file now and then: the same one
			-- from Debian and Void Linux first (the sha512 is checked).
			url = {
				"https://deb.debian.org/debian/pool/main/g/giflib/giflib_" .. version .. ".orig.tar.gz",
				"https://sources.voidlinux.org/giflib-" .. version .. "/giflib-" .. version .. ".tar.gz",
				"https://downloads.sourceforge.net/sourceforge/giflib/giflib-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/xmlto",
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
					"zoi:@core/giflib",
				},
			},
			utils = {
				required = {
					"zoi:@core/giflib",
					"zoi:@core/glibc",
				},
			},
		},
	},
})

local src = "giflib-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			export CFLAGS="${CFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2}"
			make -C "$SRC" -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	sh.run([[make -C "$SRC" PREFIX=/usr DESTDIR="$ROOT" install]], { SRC = src })
	files.remove({ "usr/lib/libgif.a" })
	if sub == "main" then
		files.keep({ "usr/lib/libgif.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libgif.so", "usr/share/man/man7" })
	elseif sub == "utils" then
		files.keep({ "usr/bin", "usr/share/man/man1" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (the tools against reference GIFs and dumps).
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libgif.so.7"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gif_lib.h"
			test -L "$ROOT/usr/lib/libgif.so"
		]],
		-- giftext describes one of upstream's sample pictures.
		utils = [[
			LD_LIBRARY_PATH="$PWD/$SRC" "$ROOT/usr/bin/giftext" "$SRC/pic/porsche.gif" | grep -q 'Screen Size'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
