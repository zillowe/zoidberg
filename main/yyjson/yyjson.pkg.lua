local version = ZOI.VERSION or "0.13.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Alpine Linux's APKBUILD
-- (sha512; Arch Linux pins the same archive by sha256). Upstream signs
-- nothing.
local sha512 =
	"6447bbb50d18a4e0d57ac3232bd23eed7f94a16cff781d4779d28c81833b8de7566e730f827f1e7e6d60a06fcbbdc41fd581a1f872901391f7a09288bb93fd40"

-- yyjson, a fast JSON library in ANSI C, as Arch Linux builds it: the
-- shared library with upstream's tests, and the README and API documents
-- (Markdown) under /usr/share/doc/yyjson. extra/fastfetch links it.
--   main: libyyjson.so.*, the documentation
--   dev:  the header, libyyjson.so, the CMake and pkg-config files

metadata({
	name = "yyjson",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "High performance JSON library written in ANSI C",
	website = "https://ibireme.github.io/yyjson/",
	git = "https://github.com/ibireme/yyjson",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "YaoYuan",
		website = "https://github.com/ibireme",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libyyjson.so" },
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
			hints = { dnf = "yyjson", pacman = "yyjson", apt = "libyyjson0" },
		},
	},
	tags = { "c", "library", "json", "parser" },
	sources = {
		{
			url = "https://github.com/ibireme/yyjson/archive/" .. version .. "/yyjson-" .. version .. ".tar.gz",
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
					"zoi:@main/yyjson",
				},
			},
		},
	},
})

local src = "yyjson-" .. version
local dev_files = { "usr/include", "usr/lib/libyyjson.so", "usr/lib/cmake", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_INSTALL_LIBDIR=lib",
			"-DBUILD_SHARED_LIBS=ON",
			"-DYYJSON_BUILD_TESTS=ON",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	-- Arch Linux's documentation.
	sh.run(
		[[
		install -Dm644 "$SRC/README.md" -t "$ROOT/usr/share/doc/yyjson"
		install -Dm644 "$SRC"/doc/*.md -t "$ROOT/usr/share/doc/yyjson"
	]],
		{ SRC = src }
	)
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
		-- Upstream's tests (Arch Linux's check()), then a read and a write
		-- through the staged library.
		main = [[
			ctest --test-dir build --output-on-failure
			ls "$ROOT"/usr/lib/libyyjson.so.* >/dev/null
			test -s "$ROOT/usr/share/doc/yyjson/README.md"
			cat > t.c <<'EOF'
#include <yyjson.h>
#include <stdlib.h>
#include <string.h>
int main(void) {
	const char *json = "{\"name\":\"zoi\",\"n\":[1,2,42]}";
	yyjson_doc *d = yyjson_read(json, strlen(json), 0);
	yyjson_val *n = yyjson_ptr_get(yyjson_doc_get_root(d), "/n/2");
	char *out = yyjson_write(d, 0, NULL);
	int ok = yyjson_get_int(n) == 42 && strcmp(out, json) == 0;
	free(out);
	yyjson_doc_free(d);
	return ok ? 0 : 1;
}
EOF
			cc t.c -o t -I"$SRC/src" "$(ls "$ROOT"/usr/lib/libyyjson.so.* | head -n 1)"
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/yyjson.h"
			test -L "$ROOT/usr/lib/libyyjson.so"
			ls "$ROOT"/usr/lib/cmake/yyjson/*.cmake >/dev/null
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
