local version = ZOI.VERSION or "1.6.7"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release), as Arch Linux downloads it,
-- pinned by the sha256 in Arch Linux's PKGBUILD (no SHA-512 of 1.6.7 is
-- published). The signature is not checked: the key Arch Linux lists
-- (Michael R Sweet, 9086C3CDC66C3F563CF8F405BE67C75EC81F3244) expired in
-- 2024 as published on the keyservers.
local sha256 = "4ca478ed8399ec0176b7cb849fd9c368305f357a985d44301d669170496e432a"

-- A small C library for reading and writing PDF files (libcupsfilters uses
-- it for its PDF filters), as Arch Linux builds it: shared only, PNG images
-- through libpng, from the shipped configure (Arch regenerates it). Split
-- into:
--   main: libpdfio.so.1
--   dev:  its headers, .so link, pkg-config file and the API manual page

metadata({
	name = "pdfio",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple C library for reading and writing PDF files",
	website = "https://www.msweet.org/pdfio/",
	git = "https://github.com/michaelrsweet/pdfio",
	license = "Apache-2.0 WITH LLVM-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael R Sweet",
		website = "https://www.msweet.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libpdfio.so" },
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
			libs = { "libpdfio.so.1" },
			hints = { dnf = "pdfio", pacman = "pdfio", apt = "libpdfio1" },
		},
	},
	tags = { "c", "library", "pdf" },
	sources = {
		{
			url = "https://github.com/michaelrsweet/pdfio/releases/download/v"
				.. version
				.. "/pdfio-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libpng",
					"zoi:@core/make",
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
					"zoi:@core/glibc",
					"zoi:@core/libpng",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/pdfio",
				},
			},
		},
	},
})

local src = "pdfio-" .. version
local dev_files = { "usr/include", "usr/lib/libpdfio.so", "usr/lib/pkgconfig", "usr/share/man/man3" }

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			export DSOFLAGS="${LDFLAGS:-}"
			./configure --prefix=/usr --enable-shared --disable-static
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Upstream's makefile installs into BUILDROOT, not DESTDIR.
	sh.run(
		[[
		make -C "$SRC" BUILDROOT="$ROOT" install
		rm -rf "$ROOT/usr/share/doc"
		rm -f "$ROOT/usr/lib/libpdfio.a"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's unit tests, then the staged library.
		autotools.make(src, { "test" })
		sh.run([[test -e "$ROOT/usr/lib/libpdfio.so.1"]])
	else
		sh.run([[
			test -f "$ROOT/usr/include/pdfio.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" pdfio
		]])
	end
	return true
end
