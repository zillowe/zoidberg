local version = ZOI.VERSION or "1.87.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (what Arch Linux builds); the hash
-- matches Fedora's sources file (SHA512). Upstream signs nothing.
local sha512 =
	"2a1953dd0c962a05dac9bb30eac311896f414c658d976008b0c2d1b3b85ec25c5fd811be3f98a37f2131ded134799ea609a667fb1eaacf42d1aca9cc5cf1bd92"

-- Leptonica, an image processing and analysis library, as Arch Linux
-- builds it: the build system is generated (autogen.sh), with GIF, JPEG,
-- PNG, TIFF, WebP, JPEG 2000 (OpenJPEG) and zlib support, and the
-- conversion programs. Tesseract (@main/tesseract) builds on it.
-- Upstream's regression tests (make check) run in test(), as Alpine Linux's
-- check() runs them (Arch Linux does not), without pngio_reg, which
-- Alpine Linux also drops (it fails with current libpng).
--   main: the library and programs
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "leptonica",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Software that is broadly useful for image processing and image analysis applications",
	website = "http://www.leptonica.org/",
	git = "https://github.com/DanBloomberg/leptonica",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dan Bloomberg",
		website = "http://www.leptonica.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"convertfilestopdf",
			"convertfilestops",
			"convertformat",
			"convertsegfilestopdf",
			"convertsegfilestops",
			"converttopdf",
			"converttops",
			"fileinfo",
			"imagetops",
			"xtractprotos",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libleptonica.so" },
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
			libs = { "libleptonica.so.6" },
			hints = { dnf = "leptonica", pacman = "leptonica", apt = "libleptonica6" },
		},
	},
	tags = { "c", "library", "image-processing", "ocr" },
	sources = {
		{
			url = "https://github.com/DanBloomberg/leptonica/archive/" .. version .. "/leptonica-" .. version .. ".tar.gz",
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
					"zoi:@core/giflib:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libtool",
					"zoi:@core/libwebp:dev",
					"zoi:@core/make",
					"zoi:@core/openjpeg2:dev",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/giflib",
					"zoi:@core/glibc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@core/libwebp",
					"zoi:@core/openjpeg2",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/leptonica",
				},
			},
		},
	},
})

local src = "leptonica-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libleptonica.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		-- pngio_reg fails with current libpng; Alpine Linux drops it too.
		sh.run(
			[[sed -i 's/ pngio_reg / /' "$SRC/prog/Makefile.am"
			! grep -q ' pngio_reg ' "$SRC/prog/Makefile.am"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && ./autogen.sh]], { SRC = src })
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/leptonica-license.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		autotools.check(src)
	end
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libleptonica.so.6"
			readelf -d "$ROOT/usr/lib/libleptonica.so.6" | grep -q 'libopenjp2'
			readelf -d "$ROOT/usr/lib/libleptonica.so.6" | grep -q 'libwebp'
			test -x "$ROOT/usr/bin/convertformat"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/leptonica/allheaders.h"
			test -L "$ROOT/usr/lib/libleptonica.so"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion lept)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
