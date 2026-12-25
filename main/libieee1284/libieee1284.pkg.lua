local version = ZOI.VERSION or "0.2.11"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the V0_2_11 tag, as Arch Linux downloads it, pinned
-- by the sha256 in Arch Linux's PKGBUILD (no SHA-512 of this archive is
-- published). Upstream signs nothing.
local sha256 = "eb6a4305f5d44f74b548c8dd41ec1103175cabb57f9661bec4af49e11f8a0238"
-- The upstream tag of a version: V0_2_11 for 0.2.11.
local tag = version:gsub("%.", "_")

-- Access to parallel port devices (SANE's parallel scanner backends, hplip),
-- as Arch Linux builds it: upstream's four Python 3 fixes (patches/, the
-- commits Arch downloads), the Python module, and the manual pages
-- (xmlto). Split into:
--   main: libieee1284.so.3, the ieee1284 Python module and libieee1284_test
--   dev:  its header, .so link and the API manual pages

metadata({
	name = "libieee1284",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to query devices connected to the parallel port",
	website = "https://github.com/twaugh/libieee1284",
	git = "https://github.com/twaugh/libieee1284",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tim Waugh",
		website = "https://github.com/twaugh",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "libieee1284_test" },
		dev = {},
	},
	sub_provides = {
		main = { "libieee1284.so" },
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
			libs = { "libieee1284.so.3" },
			hints = { dnf = "libieee1284", pacman = "libieee1284", apt = "libieee1284-3t64" },
		},
	},
	tags = { "c", "library", "parallel-port", "hardware" },
	sources = {
		{
			url = "https://github.com/twaugh/libieee1284/archive/V" .. tag .. ".tar.gz",
			name = "libieee1284-" .. version .. ".tar.gz",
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
					-- The manual pages.
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/python",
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
				optional = {
					"zoi:@core/python:for the Python module",
				},
			},
			dev = {
				required = {
					"zoi:@main/libieee1284",
				},
			},
		},
	},
})

local src = "libieee1284-" .. tag
local dev_files = { "usr/include", "usr/lib/libieee1284.so", "usr/share/man/man3" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for p in upstream_python_fix1 upstream_python_fix2; do
				patch -Np1 -F3 -i "$PKGLUADIR/patches/$p.patch"
			done
			patch -Np1 -i "$PKGLUADIR/patches/fix-python-3-compatibility.patch"
			patch -Np1 -i "$PKGLUADIR/patches/fix-python-3.12-compatibility.patch"
			./bootstrap
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--mandir=/usr/share/man", "--with-python" })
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
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libieee1284.so.3"
			test -x "$ROOT/usr/bin/libieee1284_test"
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			# Its name since the Python 3 fixes.
			PYTHONPATH="$site" python3 -c 'import ieee1284module; ieee1284module.find_ports'
		]],
		dev = [[
			test -f "$ROOT/usr/include/ieee1284.h"
			ls "$ROOT"/usr/share/man/man3/ieee1284_open.3* >/dev/null
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
