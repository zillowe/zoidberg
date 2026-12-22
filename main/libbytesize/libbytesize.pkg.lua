local version = ZOI.VERSION or "2.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (configure already generated). Upstream signs
-- nothing; the hash matches Alpine Linux's APKBUILD and Fedora's sources
-- file (sha512). Arch Linux builds GitHub's archive of the tag instead.
local sha512 =
	"90eaa77b9e2cdafa1ac9e286c11fd7304c00146d0c33e942e36636968933cc683c00de7a3f715123b302fd9b2013ac4620c52371be7c69a1b33e02570847b091"

-- As Arch Linux builds it (GMP, MPFR and PCRE2, with the Python bindings
-- and the bscalc calculator), split into:
--   main: libbytesize.so.1, bscalc, the Python bindings and translations
--   dev:  its headers, libbytesize.so and pkg-config file
-- libblockdev and udisks2 use it for their size handling.

metadata({
	name = "libbytesize",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for working with arbitrary big sizes in bytes",
	website = "https://github.com/storaged-project/libbytesize",
	git = "https://github.com/storaged-project/libbytesize",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vratislav Podzimek and the storaged project",
		website = "https://github.com/storaged-project",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "bscalc" },
		dev = {},
	},
	sub_provides = {
		main = { "libbytesize.so" },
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
			libs = { "libbytesize.so.1" },
			hints = { dnf = "libbytesize", pacman = "libbytesize", apt = "libbytesize1" },
		},
	},
	tags = { "c", "library", "storage" },
	sources = {
		{
			url = "https://github.com/storaged-project/libbytesize/releases/download/"
				.. version
				.. "/libbytesize-"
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
					"zoi:@core/gmp",
					"zoi:@core/make",
					"zoi:@core/mpfr",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					-- The Python bindings and bscalc.
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/mpfr",
					"zoi:@core/pcre2",
				},
				optional = {
					"zoi:@core/python:for the Python bindings and bscalc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libbytesize",
				},
			},
		},
	},
})

local src = "libbytesize-" .. version
local dev_files = { "usr/include", "usr/lib/libbytesize.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/libbytesize.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- The C unit tests, as Arch Linux runs them, then bscalc from the
		-- staged tree.
		autotools.check(src, { "TESTS=libbytesize_unittest.sh" })
		sh.run([=[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			test -e "$ROOT/usr/lib/libbytesize.so.1"
			PYTHONPATH="$site" "$ROOT/usr/bin/bscalc" '1 GiB + 512 MiB' | grep -q '1610612736'
		]=])
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/bytesize/bs_size.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" bytesize
		]])
	end
	return true
end
