local version = ZOI.VERSION or "1.1.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux checks no signature for it (it lists no keys),
-- so the hash pins it.
local sha512 =
	"13575fe98644dda543c6f1c114e750a5a25502c75b89477282eac9d956f87834a2126d6c2cc357f6fcff99c7eb304d290e9f928800747cf7e4d405b22febb793"
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-2-Clause",
	"CC0-1.0",
	"LGPL-2.1-only",
	"LGPL-3.0-only",
	"LicenseRef-KDE-Accepted-LGPL",
}

-- A C++ library around the Rust cssparser crate (bridged with cxx and built
-- through Corrosion), which Union parses its styles with, and its
-- cxx-rust-cssparser-parse tool, as Arch Linux builds it. The crates come
-- from rust/Cargo.lock: build() fetches them (cargo fetch --locked) and
-- then builds offline.
-- Upstream's tests need a running session (Arch Linux builds without them),
-- so test() checks the staged files instead.
--   main: the library and tool
--   dev:  the headers, .so link and CMake package

metadata({
	name = "cxx-rust-cssparser",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for parsing CSS using the Rust cssparser crate",
	website = "https://invent.kde.org/libraries/cxx-rust-cssparser",
	git = "https://invent.kde.org/libraries/cxx-rust-cssparser",
	license = "BSD-2-Clause AND CC0-1.0 AND LGPL-2.1-only AND LGPL-3.0-only AND LicenseRef-KDE-Accepted-LGPL",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cxx-rust-cssparser-parse" },
		dev = {},
	},
	sub_provides = {
		main = { "libcxx-rust-cssparser.so" },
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
			libs = { "libcxx-rust-cssparser.so.1" },
			hints = { dnf = "cxx-rust-cssparser", pacman = "cxx-rust-cssparser" },
		},
	},
	tags = { "kde", "rust", "css", "parser", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/cxx-rust-cssparser/cxx-rust-cssparser-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/rust",
					"zoi:@main/corrosion",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/cxx-rust-cssparser",
					"zoi:@main/kde/qt6-base:dev",
				},
			},
		},
	},
})

local src = "cxx-rust-cssparser-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libcxx-rust-cssparser.so",
}
-- Cargo's home in the build directory: the crates cargo fetch downloads,
-- which Corrosion's cargo metadata and cargo build then read offline.
local cargo_env = [[
export CARGO_HOME="$PWD/cargo-home"
]]

function build()
	once.run("built", function()
		sh.run(
			cargo_env
				.. [[
			cargo fetch --locked --manifest-path "$SRC/rust/Cargo.toml" \
				--target "$(rustc -vV | sed -n 's/host: //p')"
			export CARGO_NET_OFFLINE=true
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None -DBUILD_TESTING=OFF
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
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

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libcxx-rust-cssparser.so.1"
			test -x "$ROOT/usr/bin/cxx-rust-cssparser-parse"
			test ! -e "$ROOT/usr/lib/libcxx-rust-cssparser.so"
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -d "$ROOT/usr/include/cxx-rust-cssparser"
			grep -q "$VER" "$ROOT/usr/lib/cmake/cxx-rust-cssparser/cxx-rust-cssparserConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libcxx-rust-cssparser.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
