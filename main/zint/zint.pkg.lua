local version = ZOI.VERSION or "2.16.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball on SourceForge; the hash matches Alpine
-- Linux's sha512sums. Arch Linux builds the same release from git.
-- Upstream signs nothing.
local sha512 =
	"f9148492e97550f1fb0d23fd611ead315a3b5c7f135feba88a00ea198216e9b0fef53f325e123d2705ca355ce2165863e1ea76aab560361e970b0da72c63136b"

-- Arch Linux's zint package: libzint (with PNG output and the bundled GS1
-- Syntax Engine) and the zint command, with its manual page. Arch's
-- zint-qt (Zint Barcode Studio, a Qt GUI) is left out: nothing in the
-- desktop needs it. Upstream's tests fail outside its own CI (Alpine Linux
-- skips them too), so the staged command is tested instead. KDE's
-- prison (KF6) encodes barcodes with it.
--   main: libzint and zint
--   dev:  zint.h, the .so link and CMake files

metadata({
	name = "zint",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Barcode encoding library supporting over 50 symbologies",
	website = "https://zint.org.uk/",
	git = "https://github.com/zint/zint",
	license = "BSD-3-Clause AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Robin Stuart, Robert Elliott, Git Lost and the Zint contributors",
		website = "https://zint.org.uk/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "zint" },
		dev = {},
	},
	sub_provides = {
		main = { "libzint.so" },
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
			libs = { "libzint.so.2.16" },
			commands = { "zint" },
			hints = { dnf = "zint", pacman = "zint", apt = "zint" },
		},
	},
	tags = { "c", "library", "barcode", "qrcode", "cli" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/zint/zint-" .. version .. "-src.tar.gz",
				"https://distfiles.gentoo.org/distfiles/57/zint-" .. version .. "-src.tar.gz",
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/libpng",
					"zoi:@core/ninja",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/zint",
				},
			},
		},
	},
})

local src = "zint-" .. version .. "-src"
local dev_files = { "usr/include", "usr/lib/libzint.so", "usr/lib/cmake" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DZINT_SHARED=ON",
			"-DZINT_STATIC=OFF",
			"-DZINT_FRONTEND=ON",
			"-DZINT_USE_PNG=ON",
			"-DZINT_USE_GS1SE=ON",
			"-DZINT_USE_QT=OFF",
			"-DZINT_UNINSTALL=OFF",
			"-DZINT_TEST=OFF",
		})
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged command encodes a QR code as SVG and as PNG.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/zint" --version | grep -q "$VER"
			"$ROOT/usr/bin/zint" -b QRCODE -d 'Zoi' --direct --filetype=svg | grep -q '<svg'
			"$ROOT/usr/bin/zint" -b CODE128 -d 'Zoi 123' -o zint-test.png
			head -c 8 zint-test.png | grep -q 'PNG'
		]],
		dev = [[
			test -f "$ROOT/usr/include/zint.h"
			test -f "$ROOT/usr/lib/cmake/zint/zint-config.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
