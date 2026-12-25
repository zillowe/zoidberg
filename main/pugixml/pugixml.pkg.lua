local version = ZOI.VERSION or "1.16"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512). Upstream publishes no signature. Upstream later replaced the
-- file on GitHub with one without the tests, the .adoc sources and its CI
-- files (src/ and CMakeLists.txt are the same), so the original comes from
-- Gentoo's and Fedora's mirrors.
local sha512 =
	"a550e18c998d4eb7eaadcfe4db7e5616b95e04315fb571563625be1882a54a8e9ac710de79d9451f9dddea8600c898487f2d067d0916dd7abc6e3e29a1624e0b"

-- A light-weight C++ XML parser with XPath support, built as Arch Linux
-- builds it: the shared library with its CMake and pkg-config files.
--   main: the library
--   dev:  headers, .so link, CMake and pkg-config files

metadata({
	name = "pugixml",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Light-weight, simple and fast XML parser for C++ with XPath support",
	website = "https://pugixml.org/",
	git = "https://github.com/zeux/pugixml",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Arseny Kapoulkine",
		website = "https://pugixml.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libpugixml.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libpugixml.so.1" },
			hints = { dnf = "pugixml", pacman = "pugixml", apt = "libpugixml1v5" },
		},
	},
	tags = { "c++", "library", "xml", "xpath" },
	sources = {
		{
			url = {
				"https://distfiles.gentoo.org/distfiles/c0/pugixml-" .. version .. ".tar.gz",
				"https://src.fedoraproject.org/repo/pkgs/pugixml/pugixml-" .. version .. ".tar.gz/sha512/" .. sha512 .. "/pugixml-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/pugixml",
				},
			},
		},
	},
})

local src = "pugixml-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libpugixml.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-Wno-dev",
			"-DBUILD_SHARED_LIBS=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.md", "LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library parses a document and answers an XPath query.
		main = [[
			test -e "$ROOT/usr/lib/libpugixml.so.1"
			w="$(mktemp -d "$PWD/pugixml-test.XXXXXX")"
			cat > "$w/t.cpp" <<'EOF'
#include <pugixml.hpp>
#include <cstring>
int main()
{
	pugi::xml_document doc;
	if (!doc.load_string("<r><n v='1'/><n v='2'/></r>"))
		return 1;
	pugi::xpath_node n = doc.select_node("/r/n[@v='2']");
	return n && std::strcmp(n.node().attribute("v").value(), "2") == 0 ? 0 : 2;
}
EOF
			c++ -I"$SRC/src" "$w/t.cpp" -o "$w/t" -L"$ROOT/usr/lib" -l:libpugixml.so.1
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/pugixml.hpp"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion pugixml)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/pugixml/pugixml-config.cmake"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
