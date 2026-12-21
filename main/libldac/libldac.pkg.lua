local version = ZOI.VERSION or "2.0.2.3"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, which carries the AOSP libldac sources (a git
-- submodule); the hash matches Alpine Linux's sha512sums. Arch Linux builds
-- the 2.0.2.6 git tag with the submodule, for which no tarball hash is
-- published. Upstream publishes no signature.
local sha512 =
	"0e42723a1e7d748b28b13d73823fd5378a64100d5e27ae90cf3214494f3e199c526e219efd1329b2ec2b3195e1a6b3c98c8210ab7e4e6b98077199ef0f64c02e"

-- As Arch Linux builds it (hardware floating point), split as Alpine Linux:
-- main has the encoder and adaptive bit rate libraries, dev the headers, .so
-- links and pkg-config files.

metadata({
	name = "libldac",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "LDAC Bluetooth audio encoder library",
	website = "https://github.com/EHfive/ldacBT",
	git = "https://github.com/EHfive/ldacBT",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sony Corporation, the Android Open Source Project and Huang-Huang Bao",
		website = "https://github.com/EHfive/ldacBT",
	},
	-- main: libldacBT_enc.so.2 and libldacBT_abr.so.2
	-- dev: the headers, .so links and pkg-config files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libldacBT_abr.so", "libldacBT_enc.so" },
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
			libs = { "libldacBT_enc.so.2", "libldacBT_abr.so.2" },
			hints = { dnf = "libldac", pacman = "libldac", apt = "libldacbt-enc2" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"codec",
		"bluetooth",
	},
	sources = {
		{
			url = "https://github.com/EHfive/ldacBT/releases/download/v"
				.. version
				.. "/ldacBT-"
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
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
					"zoi:@main/libldac",
				},
			},
		},
	},
})

local src = "ldacBT"
local dev_files = { "usr/include", "usr/lib/libldacBT_*.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		-- The release still declares CMake 2.8 as its minimum, which
		-- current CMake refuses without the policy floor.
		cmake.configure(src, "build", {
			"-DLDAC_SOFT_FLOAT=OFF",
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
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
	-- No upstream tests: the libraries' symbols and the pkg-config files.
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libldacBT_enc.so.2"
			test -e "$ROOT/usr/lib/libldacBT_abr.so.2"
			nm -D "$ROOT/usr/lib/libldacBT_enc.so.2" | grep -q ' T ldacBT_encode$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/ldac/ldacBT.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" ldacBT-enc ldacBT-abr
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
