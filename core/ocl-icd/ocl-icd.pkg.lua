local version = ZOI.VERSION or "2.3.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD (sha256) for GitHub's archive of
-- the tag. Upstream publishes no signature.
local sha256 = "cdd7984425fa92d37273eee4180b5f57b047eda6dd8fd623e58498f844b09b75"

-- The OpenCL ICD loader (libOpenCL.so.1), as Arch Linux builds it:
-- regenerated autotools (Ruby generates the dispatch code), the manual
-- pages with asciidoc and xmlto, upstream's tests. It finds the OpenCL
-- drivers (Mesa's rusticl, vendor ICDs) listed in /etc/OpenCL/vendors.
-- core/ffmpeg links it (--enable-opencl).

metadata({
	name = "ocl-icd",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "OpenCL ICD loader",
	website = "https://github.com/OCL-dev/ocl-icd",
	git = "https://github.com/OCL-dev/ocl-icd",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Vincent Danjean, Brice Videau and the ocl-icd contributors",
		website = "https://github.com/OCL-dev/ocl-icd",
	},
	-- main: libOpenCL.so.1, cllayerinfo and their manual pages
	-- dev: ocl_icd.h, libOpenCL.so and the pkg-config files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cllayerinfo" },
		dev = {},
	},
	sub_provides = {
		main = { "libOpenCL.so" },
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
			libs = { "libOpenCL.so.1" },
			hints = { dnf = "ocl-icd", pacman = "ocl-icd", apt = "ocl-icd-libopencl1" },
		},
	},
	tags = { "c", "library", "opencl", "gpu" },
	sources = {
		{
			url = "https://github.com/OCL-dev/ocl-icd/archive/v" .. version .. ".tar.gz",
			name = "ocl-icd-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/opencl-headers",
					"zoi:@core/pkgconf",
					"zoi:@core/ruby",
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
					"zoi:@core/ocl-icd",
					"zoi:@core/opencl-headers",
				},
			},
		},
	},
})

local src = "ocl-icd-" .. version

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives or duplicated documentation.
	autotools.install(src)
	files.remove({ "usr/lib/*.la", "usr/share/doc" })
	if sub == "main" then
		files.keep({ "usr/lib/libOpenCL.so.*", "usr/bin", "usr/share/man" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libOpenCL.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (dummy ICDs loaded through the dispatcher).
		main = [[
			make -C "$SRC" -k check
			test -e "$ROOT/usr/lib/libOpenCL.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/ocl_icd.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" OpenCL ocl-icd
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
