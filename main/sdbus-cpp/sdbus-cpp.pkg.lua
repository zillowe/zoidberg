local version = ZOI.VERSION or "2.4.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (upstream publishes no tarball of
-- its own); the hash matches Fedora's sources file (sha512). Upstream
-- publishes no signature.
local sha512 =
	"226e601dc2c47f11728fc85e4c07dd2b5db52a4e3e3ffaadaf1be3abbbf7124731a28b1b60690d60d63fa6c8337b6c47df2194267d4ac2d8669647d9d64a98b2"

-- sdbus-c++, a high-level C++20 D-Bus library on the system libsystemd
-- (sd-bus), built as Arch Linux builds it: the shared library, the
-- sdbus-c++-xml2cpp stub generator (-DSDBUSCPP_BUILD_CODEGEN=ON, on expat)
-- and upstream's text documentation (-DSDBUSCPP_BUILD_DOCS=ON; the Doxygen
-- API reference is off, as Arch). The tests are not built (as Arch; the
-- integration tests need a system bus and a policy file). Split as Fedora
-- splits it:
--   main:  the library and the documentation
--   dev:   headers, .so link, CMake and pkg-config files
--   tools: sdbus-c++-xml2cpp and its CMake and pkg-config files

metadata({
	name = "sdbus-cpp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "High-level C++ D-Bus library designed to provide an expressive, easy-to-use API",
	website = "https://github.com/Kistler-Group/sdbus-cpp",
	git = "https://github.com/Kistler-Group/sdbus-cpp",
	-- As Arch Linux lists it: the LGPL 2.1 with upstream's exception for
	-- template code and inline functions (COPYING-LGPL-Exception).
	license = "LGPL-2.1-only AND LicenseRef-sdbus-cpp-LGPL-Exception-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kistler Group and the sdbus-c++ contributors",
		website = "https://github.com/Kistler-Group/sdbus-cpp",
	},
	sub_packages = { "main", "dev", "tools" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		tools = { "sdbus-c++-xml2cpp" },
	},
	sub_provides = {
		main = { "libsdbus-c++.so" },
		dev = {},
		tools = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libsdbus-c++.so.2" },
			hints = { dnf = "sdbus-cpp", pacman = "sdbus-cpp", apt = "libsdbus-c++2" },
		},
		tools = {
			commands = { "sdbus-c++-xml2cpp" },
			hints = { dnf = "sdbus-cpp-tools", pacman = "sdbus-cpp", apt = "libsdbus-c++-bin" },
		},
	},
	tags = { "c++", "library", "dbus", "ipc" },
	sources = {
		{
			url = "https://github.com/Kistler-Group/sdbus-cpp/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "sdbus-cpp-" .. version .. ".tar.gz",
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
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd:libs",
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
					"zoi:@core/systemd:libs",
				},
			},
			dev = {
				required = {
					"zoi:@core/systemd:libs",
					"zoi:@main/sdbus-cpp",
				},
			},
			tools = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
		},
	},
})

local src = "sdbus-cpp-" .. version
local tools_files = {
	"usr/bin",
	"usr/lib/cmake/sdbus-c++-tools",
	"usr/lib/pkgconfig/sdbus-c++-tools.pc",
}
local dev_files = {
	"usr/include",
	"usr/lib/libsdbus-c++.so",
	"usr/lib/cmake/sdbus-c++",
	"usr/lib/pkgconfig/sdbus-c++.pc",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=Release",
			"-DSDBUSCPP_BUILD_CODEGEN=ON",
			"-DSDBUSCPP_BUILD_DOCS=ON",
			"-DSDBUSCPP_BUILD_TESTS=OFF",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove(tools_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "tools" then
		files.keep(tools_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING-LGPL-Exception")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library links libsystemd and round-trips a value
		-- through a D-Bus variant (no bus needed).
		main = [[
			test -e "$ROOT/usr/lib/libsdbus-c++.so.2"
			readelf -d "$ROOT/usr/lib/libsdbus-c++.so.2" | grep -q 'libsystemd\.so\.0'
			test -f "$ROOT/usr/share/doc/sdbus-c++/README.md"
			w="$(mktemp -d "$PWD/sdbus-test.XXXXXX")"
			cat > "$w/t.cpp" <<'EOF'
#include <sdbus-c++/sdbus-c++.h>
#include <string>
int main()
{
	sdbus::Variant v{std::string{"zoi"}};
	return v.get<std::string>() == "zoi" && v.containsValueOfType<std::string>() ? 0 : 1;
}
EOF
			c++ -std=c++20 -I"$SRC/include" "$w/t.cpp" -o "$w/t" -L"$ROOT/usr/lib" -l:libsdbus-c++.so.2
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/sdbus-c++/sdbus-c++.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion sdbus-c++)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/sdbus-c++/sdbus-c++-config.cmake"
		]],
		-- The generator writes a proxy header from an interface description.
		tools = [[
			w="$(mktemp -d "$PWD/xml2cpp-test.XXXXXX")"
			cat > "$w/i.xml" <<'EOF'
<node>
  <interface name="org.example.Test">
    <method name="Ping"><arg type="s" direction="out"/></method>
  </interface>
</node>
EOF
			"$ROOT/usr/bin/sdbus-c++-xml2cpp" --proxy="$w/proxy.h" "$w/i.xml"
			grep -q 'Ping' "$w/proxy.h"
			rm -rf "$w"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
