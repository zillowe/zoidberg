local version = ZOI.VERSION or "0.9.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Gentoo downloads it; the hash
-- matches Gentoo's Manifest (SHA512). Arch Linux builds the same tag from
-- git. Upstream signs nothing.
local sha512 =
	"59f730e8c5744f1ccd542c1144db8d4d949012f72aab0b84ba4a818db25a0f847569b61238ab72ed5b0b2e9482b8d5007651b7185f4ca9e99045d5160259b565"

-- yaml-cpp, a YAML 1.2 parser and emitter for C++, as Arch Linux builds
-- it: shared, with the contrib parts. OpenColorIO (@main/opencolorio)
-- reads its configs with it. Upstream's tests are built and run, as Arch
-- Linux, against the system GoogleTest (@core/gtest) instead of the
-- bundled copy, as Gentoo. The parse tools (no install rule) and the
-- clang-format target are off.
--   main: libyaml-cpp
--   dev:  the headers, .so link, pkg-config file and CMake package

metadata({
	name = "yaml-cpp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "YAML parser and emitter in C++, written around the YAML 1.2 spec",
	website = "https://github.com/jbeder/yaml-cpp",
	git = "https://github.com/jbeder/yaml-cpp",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jesse Beder and the yaml-cpp contributors",
		website = "https://github.com/jbeder/yaml-cpp",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libyaml-cpp.so" },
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
			libs = { "libyaml-cpp.so.0.9" },
			hints = { dnf = "yaml-cpp", pacman = "yaml-cpp", apt = "libyaml-cpp0.9" },
		},
	},
	tags = { "c++", "library", "yaml", "parser" },
	sources = {
		{
			url = "https://github.com/jbeder/yaml-cpp/archive/refs/tags/yaml-cpp-" .. version .. ".tar.gz",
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
					"zoi:@core/gtest:dev",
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
					"zoi:@main/yaml-cpp",
				},
			},
		},
	},
})

local src = "yaml-cpp-yaml-cpp-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libyaml-cpp.so",
	"usr/lib/pkgconfig",
	"usr/lib/cmake",
}

function build()
	once.run("built", function()
		sh.run([[rm -r "$SRC"/test/googletest-*]], { SRC = src })
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DYAML_BUILD_SHARED_LIBS=ON",
			-- GoogleTest 1.17 needs C++17 (upstream's default is C++11).
			"-DCMAKE_CXX_STANDARD=17",
			"-DYAML_CPP_BUILD_TESTS=ON",
			"-DYAML_USE_SYSTEM_GTEST=ON",
			"-DYAML_CPP_BUILD_TOOLS=OFF",
			"-DYAML_CPP_FORMAT_SOURCE=OFF",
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
	local checks = {
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			test -e "$ROOT/usr/lib/libyaml-cpp.so.0.9"
			test ! -e "$ROOT/usr/include"
		]],
		-- A program built with the staged headers and library parses and
		-- emits a document.
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion yaml-cpp)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/yaml-cpp/yaml-cpp-config.cmake"
			cat > yaml-test.cpp <<'CPP'
#include <yaml-cpp/yaml.h>
int main()
{
	YAML::Node n = YAML::Load("name: zoi\nlist: [1, 2, 3]\n");
	if (n["name"].as<std::string>() != "zoi" || n["list"][2].as<int>() != 3)
		return 1;
	YAML::Emitter out;
	out << n;
	return out.good() ? 0 : 1;
}
CPP
			g++ -std=c++17 -I"$ROOT/usr/include" yaml-test.cpp -o yaml-test \
				-L"$PWD/build" -lyaml-cpp
			LD_LIBRARY_PATH="$PWD/build" ./yaml-test
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
