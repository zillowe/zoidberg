local version = ZOI.VERSION or "1.8.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archives of the release tags of Nayuki's library and of the
-- EasyCoding CMake build for it (Fedora's maintainer's, which Fedora,
-- Gentoo and Arch Linux's qrcodegencpp-cmake use); both hashes match
-- Gentoo's Manifest (sha512). Neither project publishes a tarball of its
-- own or signs releases.
local sha512 =
	"0cdf0873e71aed124fc7357da86fb26f23fd26432f94c9752fa5a044085b26e5aece2115134d0e50213ff24be7c55818e7dec31205a68751065bc82ab0c2c6ac"
local cmake_version = version .. "-cmake3"
local cmake_sha512 =
	"3dad9f19ea412049881e3a2d7f9f561b15ea81b3829fa295be6b67007d620ff29f7415d96c0781e58b7342af3fa4bae1c2ecbf3a8e599b9091edb79f6f2904be"

-- Nayuki's QR Code generator library, its C (libqrcodegen) and C++
-- (libqrcodegencpp) implementations as shared libraries, built with the
-- EasyCoding CMake files as Fedora (libqrcodegen, libqrcodegencpp) and
-- Gentoo (dev-libs/qr-code-generator) do, with CMake packages and
-- pkg-config files; upstream's C test suite runs. obs-studio uses the C++
-- library (qrcodegencpp) for its obs-websocket connection QR code. The
-- Java, Python, Rust and TypeScript implementations are not packaged.
--   main: libqrcodegen.so.1, libqrcodegencpp.so.1
--   dev:  the headers, .so links, CMake packages and pkg-config files

metadata({
	name = "qrcodegen",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "High-quality QR Code generator library (C and C++)",
	website = "https://www.nayuki.io/page/qr-code-generator-library",
	git = "https://github.com/nayuki/QR-Code-generator",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Project Nayuki",
		website = "https://www.nayuki.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libqrcodegen.so", "libqrcodegencpp.so" },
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
			libs = { "libqrcodegencpp.so.1" },
			hints = { dnf = "libqrcodegencpp", pacman = "qrcodegencpp-cmake" },
		},
	},
	tags = { "c", "c++", "library", "qr-code" },
	sources = {
		{
			url = "https://github.com/nayuki/QR-Code-generator/archive/v" .. version .. ".tar.gz",
			name = "qr-code-generator-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/EasyCoding/qrcodegen-cmake/archive/v" .. cmake_version .. ".tar.gz",
			name = "qr-code-generator-" .. cmake_version .. ".tar.gz",
			sha512 = cmake_sha512,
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
					"zoi:@main/qrcodegen",
				},
			},
		},
	},
})

local src = "QR-Code-generator-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libqrcodegen.so",
	"usr/lib/libqrcodegencpp.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function prepare()
	-- The CMake files into the project root, as Gentoo does (with their
	-- own MIT license as LICENSE.cmake). Nayuki's library has its license
	-- only in the Readme's last section, which is copied out for
	-- zlicense().
	once.run("prepared", function()
		sh.run(
			[[
			cp -a "qrcodegen-cmake-$CMAKE_VER"/cmake "qrcodegen-cmake-$CMAKE_VER"/CMakeLists.txt "$SRC"/
			cp "qrcodegen-cmake-$CMAKE_VER"/LICENSE "$SRC"/LICENSE.cmake
			sed -n '/^License$/,$p' "$SRC"/Readme.markdown > "$SRC"/LICENSE
			grep -q 'Permission is hereby granted' "$SRC"/LICENSE
		]],
			{ SRC = src, CMAKE_VER = cmake_version }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_TESTS=ON",
			"-DBUILD_EXAMPLES=OFF",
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
	zlicense(src .. "/LICENSE.cmake")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's C tests, then a QR code made through the staged C++
		-- library.
		main = [=[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libqrcodegencpp.so.1"
			w="$(mktemp -d "$PWD/qrcodegen-test.XXXXXX")"
			cat > "$w/t.cc" <<'EOF'
#include <qrcodegen.hpp>
int main() {
	auto qr = qrcodegen::QrCode::encodeText("zoi", qrcodegen::QrCode::Ecc::MEDIUM);
	return qr.getSize() == 21 ? 0 : 1;
}
EOF
			g++ -std=c++17 -I"$SRC/cpp" -o "$w/t" "$w/t.cc" -L"$ROOT/usr/lib" -l:libqrcodegencpp.so.1
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]=],
		dev = [[
			test -f "$ROOT/usr/include/qrcodegencpp/qrcodegen.hpp"
			test -f "$ROOT/usr/include/qrcodegen/qrcodegen.h"
			test -f "$ROOT/usr/lib/cmake/qrcodegencpp/qrcodegencpp-config.cmake"
			test -L "$ROOT/usr/lib/libqrcodegencpp.so"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" qrcodegen qrcodegencpp
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
