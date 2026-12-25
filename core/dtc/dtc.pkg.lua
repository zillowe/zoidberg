local version = ZOI.VERSION or "1.7.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The kernel.org release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds the 1.8.1 git tag, for which no distribution
-- publishes a tarball hash yet. kernel.org signs the uncompressed tar
-- (.tar.sign), which this does not check.
local sha512 =
	"30f3611175a5c29556282f3f2894701a5837eb869608d89d78c280af448bbc3a5b6c83f51c28f991847c0eb7c42aa57599bbc31433f1b3b2c8d162cb2169b91f"

-- The Device Tree Compiler and libfdt (which QEMU's ARM, RISC-V and other
-- machines use to build their device trees), as Arch Linux builds it: YAML
-- output (libyaml), split into main and dev. Without pylibfdt (Arch's
-- optional Python bindings): 1.7.2 installs them with `setup.py install`,
-- which current setuptools no longer supports. patches/ has upstream's fix
-- for the const qualifiers that glibc 2.43's memchr and strrchr keep.

metadata({
	name = "dtc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Device Tree Compiler and the libfdt library",
	website = "https://www.devicetree.org/",
	git = "https://git.kernel.org/pub/scm/utils/dtc/dtc.git",
	-- dtc is GPL-2.0-or-later; libfdt GPL-2.0-or-later OR BSD-2-Clause.
	license = "GPL-2.0-or-later AND (GPL-2.0-or-later OR BSD-2-Clause)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Gibson, Jon Loeliger and the dtc contributors",
		website = "https://git.kernel.org/pub/scm/utils/dtc/dtc.git",
	},
	-- main: dtc, the fdt* tools and libfdt.so.1
	-- dev: libfdt's headers, libfdt.so, static library and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"convert-dtsv0",
			"dtc",
			"dtdiff",
			"fdtdump",
			"fdtget",
			"fdtoverlay",
			"fdtput",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libfdt.so" },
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
			libs = { "libfdt.so.1" },
			commands = { "dtc" },
			hints = { dnf = "dtc", pacman = "dtc", apt = "device-tree-compiler" },
		},
	},
	tags = { "c", "library", "cli", "devicetree", "embedded" },
	sources = {
		{
			url = {
				"https://kernel.org/pub/software/utils/dtc/dtc-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/software/utils/dtc/dtc-" .. version .. ".tar.xz",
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
					"zoi:@core/bison",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/libyaml",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- The test suite runs under it, as Arch Linux's.
					"zoi:@core/valgrind",
					"zoi:@core/valgrind:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- dtdiff is a bash script
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/libyaml",
				},
			},
			dev = {
				required = {
					"zoi:@core/dtc",
				},
			},
		},
	},
})

local src = "dtc-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-fix-discarded-const-qualifiers.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dpython=disabled" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/bin", "usr/lib/libfdt.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/bin", "usr/lib/libfdt.so.*" })
	end

	zlicense(src .. "/README.license")
	zlicense(src .. "/GPL")
	zlicense(src .. "/BSD-2-Clause")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite, as Arch Linux runs it; then the staged dtc
		-- compiles a device tree source and decompiles the blob.
		meson.test("build")
		sh.run(
			[[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/dtc" --version | grep -F "$VER"
			printf '/dts-v1/;\n/ { compatible = "zoi,test"; node { prop = <1 2>; }; };\n' > dtc-test.dts
			"$ROOT/usr/bin/dtc" -I dts -O dtb -o dtc-test.dtb dtc-test.dts
			test "$("$ROOT/usr/bin/fdtget" dtc-test.dtb /node prop)" = "1 2"
			"$ROOT/usr/bin/dtc" -I dtb -O dts dtc-test.dtb | grep -q 'zoi,test'
		]],
			{ VER = version }
		)
	elseif sub == "dev" then
		sh.run([[
			test -f "$ROOT/usr/include/libfdt.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libfdt
		]])
	end
	return true
end
