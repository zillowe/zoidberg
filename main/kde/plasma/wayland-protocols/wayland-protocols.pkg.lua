local version = ZOI.VERSION or "1.23.0"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball; the hash matches Fedora's sources file (SHA512),
-- and the release is checked against its signature.
local sha512 =
	"d8f1bb78aafcdeebfeb4431507198e9f2a786c0407bdaa6417aa8d6a68e62397fd2ee9c0b1cfc0622200fc55596dfe91db40c887331609cb1a514077358b79f7"
-- Bhushan Shah (one of the keys Arch Linux lists), whose signing subkey
-- signed 1.23.0. keys.openpgp.org does not serve the key, so the committed
-- copy is keyserver.ubuntu.com's (bound with SHA-256). Arch Linux also
-- lists Aleix Pol Gonzalez, Vlad Zahorodnii and Jonathan Esk-Riddell; a
-- release one of them signs needs their key added.
local signing_keys = {
	"0AAC775BB6437A8D9AF7A3ACFE0784117FBCE11D",
}

-- As Arch Linux builds it: the Wayland protocol descriptions of KDE Plasma
-- (KWin and the Plasma shell) and the CMake package that finds them, with
-- upstream's tests (every protocol through wayland-scanner --strict, and
-- the generated code compiled).

metadata({
	name = "wayland-protocols",
	repo = "main/kde/plasma",
	version = version,
	revision = "1",
	description = "Plasma Specific Protocols for Wayland",
	website = "https://kde.org/plasma-desktop",
	git = "https://invent.kde.org/libraries/plasma-wayland-protocols",
	license = "LGPL-2.1-or-later AND MIT AND MIT-CMU AND BSD-3-Clause AND CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	replaces = { "@main/kde/plasma-wayland-protocols<=1.23.0" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/share/plasma-wayland-protocols/blur.xml" },
		hints = {
			dnf = "plasma-wayland-protocols-devel",
			pacman = "plasma-wayland-protocols",
			apt = "plasma-wayland-protocols",
		},
	},
	tags = { "wayland", "protocols", "kde", "plasma" },
	sources = {
		{
			url = "https://download.kde.org/stable/plasma-wayland-protocols/plasma-wayland-protocols-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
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
					-- wayland-scanner and the client headers, for the tests
					"zoi:@core/wayland",
					"zoi:@main/kde/extra-cmake-modules",
				},
			},
		},
	},
})

local src = "plasma-wayland-protocols-" .. version

function build()
	once.run("built", function()
		-- Only XML files are installed, so Qt is not needed: ECM insists on
		-- Qt 6's qtpaths for its install paths, but not on Qt 5's qmake.
		cmake.configure(src, "build", { "-DBUILD_TESTING=ON", "-DBUILD_WITH_QT6=OFF" })
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSES/LGPL-2.1-or-later.txt")
	zlicense(src .. "/LICENSES/MIT.txt")
	zlicense(src .. "/LICENSES/MIT-CMU.txt")
	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/CC0-1.0.txt")
end

function test()
	-- Upstream's tests, then the staged files found through the CMake
	-- package.
	sh.run(
		[[
		ctest --test-dir build --output-on-failure -j"$(nproc)"
		d="$ROOT/usr/share/plasma-wayland-protocols"
		test -s "$d/blur.xml"
		test -s "$d/plasma-shell.xml"
		test -s "$d/kde-output-device-v2.xml"
		rm -rf pwp-test && mkdir -p pwp-test
		cat > pwp-test/CMakeLists.txt <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(pwptest NONE)
find_package(PlasmaWaylandProtocols "${VER}" REQUIRED)
if(NOT EXISTS "${PLASMA_WAYLAND_PROTOCOLS_DIR}/blur.xml")
  message(FATAL_ERROR "PLASMA_WAYLAND_PROTOCOLS_DIR")
endif()
EOF
		cmake -S pwp-test -B pwp-test/build -DVER="$VER" \
			-DPlasmaWaylandProtocols_DIR="$ROOT/usr/share/cmake/PlasmaWaylandProtocols"
	]],
		{ VER = version }
	)
	return true
end
