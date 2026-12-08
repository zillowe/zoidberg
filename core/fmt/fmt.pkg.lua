local version = ZOI.VERSION or "12.2.1"
local sha512 = "8b89740931af92f898ce2ce5ec312275acb2ec1175991360e0058132b487f4afe4fe16057bcde87d666173a707cb846c7d538e5dd2a99b3ddf19250f4b1a4f81"
-- Upstream publishes no signature. The hash matches Alpine Linux's APKBUILD
-- (Arch Linux builds 12.2.0 from the git tag).

metadata({
	name = "fmt",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Open-source formatting library for C++",
	website = "https://fmt.dev/",
	git = "https://github.com/fmtlib/fmt",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Victor Zverovich and the fmt contributors",
		website = "https://github.com/fmtlib/fmt",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	provides = { "libfmt.so" },
	tags = { "cpp", "library", "formatting" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@main/unzip",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "fmt-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://github.com/fmtlib/fmt/releases/download/$VER/fmt-$VER.zip" -o "fmt-$VER.zip"
		echo "$SHA512  fmt-$VER.zip" | sha512sum -c -
	]],
		opts
	)
	cmd(
		[[
		unzip -q "fmt-$VER.zip"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		# As Arch Linux, without the documentation (mkdocs, npm).
		cmake -S "$TOP" -B build -G Ninja -DCMAKE_BUILD_TYPE=None -DCMAKE_INSTALL_PREFIX=/usr \
			-DBUILD_SHARED_LIBS=ON -DFMT_TEST=OFF -DFMT_DOC=OFF -Wno-dev
		cmake --build build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		DESTDIR="$ROOT" cmake --install build --component fmt_core
	]],
		opts
	)
	zlicense("fmt-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libfmt.so" && test -f "$ROOT/usr/include/fmt/format.h"
	]],
		opts
	)
	return true
end
