local version = ZOI.VERSION or "1.7.19"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Arch Linux's PKGBUILD and
-- Alpine Linux's APKBUILD (sha512). Upstream signs nothing.
local sha512 =
	"7b22bdd05b8e0bf8b24ab79db128dbab9f8c2c167f4b1d3073922b8ff1e0f0e8917322283d6d4091002f014f42692984f4f641761f05965d3b66fb3eca14dc46"

-- cJSON as Arch Linux builds it: the shared library with cJSON_Utils
-- (JSON Pointer, Patch and Merge Patch), with upstream's tests. CMake 4
-- needs Arch's policy-minimum flag for the old cmake_minimum_required.
-- @core/librist links it instead of its bundled copy.
--   main: libcjson.so.1, libcjson_utils.so.1
--   dev:  the headers, the .so links, the CMake and pkg-config files

metadata({
	name = "cjson",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Ultralightweight JSON parser in ANSI C",
	website = "https://github.com/DaveGamble/cJSON",
	git = "https://github.com/DaveGamble/cJSON",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dave Gamble and the cJSON contributors",
		website = "https://github.com/DaveGamble/cJSON",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libcjson.so", "libcjson_utils.so" },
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
			libs = { "libcjson.so.1", "libcjson_utils.so.1" },
			hints = { dnf = "cjson", pacman = "cjson", apt = "libcjson1" },
		},
	},
	tags = { "c", "library", "json", "parser" },
	sources = {
		{
			url = "https://github.com/DaveGamble/cJSON/archive/v" .. version .. "/cJSON-" .. version .. ".tar.gz",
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
					"zoi:@main/cjson",
				},
			},
		},
	},
})

local src = "cJSON-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libcjson.so",
	"usr/lib/libcjson_utils.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DENABLE_CJSON_UTILS=ON",
			"-DENABLE_CJSON_TEST=ON",
			"-DCMAKE_INSTALL_LIBDIR=lib",
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
			"-Wno-dev",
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
		-- Upstream's tests (Arch Linux's check()), then a parse and a
		-- JSON Pointer lookup through the staged libraries.
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libcjson.so.1"
			cat > t.c <<'EOF'
#include <cJSON.h>
#include <cJSON_Utils.h>
int main(void) {
	cJSON *j = cJSON_Parse("{\"a\":{\"b\":[1,2,42]}}");
	cJSON *v = cJSONUtils_GetPointer(j, "/a/b/2");
	int ok = v && cJSON_IsNumber(v) && v->valueint == 42;
	cJSON_Delete(j);
	return ok ? 0 : 1;
}
EOF
			cc t.c -o t -I"$SRC" -L"$ROOT/usr/lib" -l:libcjson_utils.so.1 -l:libcjson.so.1
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/cjson/cJSON.h"
			test -f "$ROOT/usr/include/cjson/cJSON_Utils.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libcjson)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
