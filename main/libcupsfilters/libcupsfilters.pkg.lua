local version = ZOI.VERSION or "2.2.1.r125.gc13d9e8"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Like Arch Linux and Fedora, a git snapshot of the master branch: its PDF
-- code moved from QPDF to PDFio after the 2.1 releases. This is the commit
-- Fedora builds (125 commits after 2.2.1, 2026-11-25), GitHub's archive of
-- it; the hash matches Fedora's sources file (sha512). Upstream signs
-- nothing.
local sha512 =
	"0c8813fe6d384c9e17dcc2c1633239454e3296eb8c5dbfc4c18069c8f5fea1f75a93f2f474bee0326dfc337b70be45dc56be71a0c1a4a9312705c6c7e86b9a1c"
local commit = "c13d9e86ec065ddfb7f5103b27a96eaeb0211daf"

-- The filter functions of the former cups-filters (PDF, raster, images,
-- text, colour management) as a library, built as Arch Linux builds it:
-- PDFio, libjpeg-turbo, libpng, libtiff, JPEG XL, libexif, Little CMS,
-- fontconfig, D-Bus colour management, Ghostscript and Poppler's pdftoppm as
-- renderers, no MuPDF (--disable-mutool). Split into:
--   main: libcupsfilters.so.2, its data and the banner templates
--   dev:  its headers, .so link and pkg-config file
-- Runs Ghostscript (gs) and Poppler (pdftoppm) at run time.

metadata({
	name = "libcupsfilters",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "OpenPrinting filter functions of the former cups-filters as a library",
	website = "https://github.com/OpenPrinting/libcupsfilters",
	git = "https://github.com/OpenPrinting/libcupsfilters",
	license = "Apache-2.0 WITH LLVM-exception",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OpenPrinting",
		website = "https://openprinting.github.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libcupsfilters.so" },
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
			libs = { "libcupsfilters.so.2" },
			hints = { dnf = "libcupsfilters", pacman = "libcupsfilters", apt = "libcupsfilters2t64" },
		},
	},
	tags = { "c", "library", "printing", "pdf" },
	sources = {
		{
			url = "https://github.com/OpenPrinting/libcupsfilters/archive/" .. commit .. ".tar.gz",
			name = "libcupsfilters-" .. commit .. ".tar.gz",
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
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/lcms2:dev",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl:dev",
					"zoi:@core/libpng",
					"zoi:@core/libtiff:dev",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/cups:dev",
					"zoi:@main/ghostscript",
					"zoi:@main/libexif:dev",
					"zoi:@main/pdfio:dev",
					"zoi:@main/poppler",
					-- upstream's tests render text with DejaVu Sans
					"zoi:@main/fonts/ttf-dejavu",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/dbus",
					"zoi:@core/fontconfig",
					"zoi:@core/glibc",
					"zoi:@core/lcms2",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/libjxl",
					"zoi:@core/libpng",
					"zoi:@core/libtiff",
					"zoi:@main/cups:libs",
					"zoi:@main/ghostscript",
					"zoi:@main/libexif",
					"zoi:@main/pdfio",
					-- pdftoppm
					"zoi:@main/poppler",
				},
			},
			dev = {
				required = {
					"zoi:@main/cups:dev",
					"zoi:@main/libcupsfilters",
					-- Its .pc files require these.
					"zoi:@main/pdfio:dev",
				},
			},
		},
	},
})

local src = "libcupsfilters-" .. commit
local dev_files = { "usr/include", "usr/lib/libcupsfilters.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -vfi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--disable-static",
			"--sysconfdir=/etc",
			"--sbindir=/usr/bin",
			"--localstatedir=/var",
			"--disable-mutool",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then the staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libcupsfilters.so.2"
			readelf -d "$ROOT/usr/lib/libcupsfilters.so.2" | grep -q 'libpdfio'
		]],
		dev = [[pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libcupsfilters]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
