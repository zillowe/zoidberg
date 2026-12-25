local version = ZOI.VERSION or "1.0.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Alpine Linux's APKBUILD (SHA512). Arch Linux builds the git tag. Upstream
-- signs nothing.
local sha512 =
	"64ef44b1e639890004f31d5d42844ba25ed558f0a118f1dad9bc3f4dcad2457e51b825a13df849659b0e15afc78f528f330b03be94cdf156bd95b62dc419494a"

-- libiptcdata, the IPTC photo metadata library, as Arch Linux builds it:
-- the library, the iptc tool, the gtk-doc reference and the Python
-- bindings. localsearch extracts IPTC metadata from JPEG files with it.
--   main:   libiptcdata.so.0, the iptc tool and its translations
--   dev:    the headers, .so link and pkg-config file
--   docs:   the API reference (gtk-doc)
--   python: the iptcdata Python module

metadata({
	name = "libiptcdata",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for manipulating the IPTC metadata of images",
	website = "https://libiptcdata.sourceforge.net/",
	git = "https://github.com/ianw/libiptcdata",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Moore and the libiptcdata contributors",
		website = "https://github.com/ianw/libiptcdata",
	},
	sub_packages = { "main", "dev", "docs", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "iptc" },
		dev = {},
		docs = {},
		python = {},
	},
	sub_provides = {
		main = { "libiptcdata.so" },
		dev = {},
		docs = {},
		python = {},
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
			libs = { "libiptcdata.so.0" },
			hints = { dnf = "libiptcdata", pacman = "libiptcdata", apt = "libiptcdata0" },
		},
	},
	tags = { "c", "library", "image", "metadata", "iptc" },
	sources = {
		{
			url = "https://github.com/ianw/libiptcdata/releases/download/release_"
				.. version:gsub("%.", "_")
				.. "/libiptcdata-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/gettext",
					"zoi:@core/gtk-doc",
					"zoi:@core/libjpeg-turbo",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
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
				optional = {
					"zoi:@main/libiptcdata:python:for the Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/libiptcdata",
				},
			},
			docs = {},
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@main/libiptcdata",
				},
			},
		},
	},
})

local src = "libiptcdata-" .. version
local dev_files = { "usr/include", "usr/lib/libiptcdata.so", "usr/lib/pkgconfig" }
local python_files = { "usr/lib/python*" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--enable-gtk-doc",
			"--enable-python",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(python_files)
		files.remove({ "usr/share/gtk-doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/gtk-doc" })
	elseif sub == "python" then
		files.keep(python_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream has no test suite: the staged iptc tool writes a
		-- caption into a JPEG and reads it back.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libiptcdata.so.0"
			# A grey JPEG from libjpeg-turbo's cjpeg (iptc cannot parse one
			# whose image data is only a few bytes).
			printf 'P5\n128 128\n255\n' > t.pgm
			head -c 16384 /dev/zero >> t.pgm
			cjpeg t.pgm > t.jpg
			"$ROOT/usr/bin/iptc" -a Caption -v "zoi test" t.jpg
			"$ROOT/usr/bin/iptc" t.jpg | grep -q 'zoi test'
			rm -f t.pgm t.jpg t.jpg~
		]],
		dev = [[
			test -f "$ROOT/usr/include/libiptcdata/iptc-data.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libiptcdata)" = "$VER"
		]],
		docs = [[
			test -d "$ROOT/usr/share/gtk-doc/html/libiptcdata"
		]],
		python = [[
			mod="$(find "$ROOT/usr/lib" -name 'iptcdata*.so' | head -n1)"
			test -n "$mod"
			LD_LIBRARY_PATH="$SRC/libiptcdata/.libs" PYTHONPATH="$(dirname "$mod")" python3 -c 'import iptcdata'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
