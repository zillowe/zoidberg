local version = ZOI.VERSION or "4.3.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (upstream publishes no tarball of
-- its own); the hash matches Arch Linux's sha256sums. Fedora and Alpine
-- Linux are still at 4.2.6. Upstream publishes no signature.
local sha256 = "e9eb6be555c30fbef87e5a07333fcff6ef8c5bbbdc5710321bbad7ebae0612a7"

-- A small ini file parser in C, built as Arch Linux builds it: the shared
-- library only (-DBUILD_STATIC_LIBS=OFF), with its CMake and pkg-config
-- files; the Doxygen HTML reference is off (upstream's default, as Arch)
-- and the tests are not built (they need the Unity test framework, which
-- is not packaged).
--   main: the library
--   dev:  headers, .so link, CMake and pkg-config files

metadata({
	name = "iniparser",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A free stand-alone ini file parsing library written in portable ANSI C",
	website = "https://gitlab.com/iniparser/iniparser",
	git = "https://github.com/ndevilla/iniparser",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Nicolas Devillard and the iniparser contributors",
		website = "https://gitlab.com/iniparser/iniparser",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libiniparser.so" },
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
			libs = { "libiniparser.so.4" },
			hints = { dnf = "iniparser", pacman = "iniparser", apt = "libiniparser4" },
		},
	},
	tags = { "c", "library", "ini", "parser", "configuration" },
	sources = {
		{
			url = "https://github.com/ndevilla/iniparser/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "iniparser-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@main/iniparser",
				},
			},
		},
	},
})

local src = "iniparser-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libiniparser.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
			"-DBUILD_STATIC_LIBS=OFF",
			"-DBUILD_DOCS=OFF",
			"-DBUILD_EXAMPLES=OFF",
			"-DBUILD_TESTING=OFF",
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

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library reads a section key and a default.
		main = [[
			test -e "$ROOT/usr/lib/libiniparser.so.4"
			w="$(mktemp -d "$PWD/iniparser-test.XXXXXX")"
			printf '[core]\nname = zoi\ncount = 3\n' > "$w/t.ini"
			cat > "$w/t.c" <<'EOF'
#include <iniparser.h>
#include <string.h>
int main(int argc, char **argv)
{
	dictionary *d;
	int ok;
	(void)argc;
	d = iniparser_load(argv[1]);
	if (!d)
		return 1;
	ok = strcmp(iniparser_getstring(d, "core:name", ""), "zoi") == 0
		&& iniparser_getint(d, "core:count", 0) == 3
		&& iniparser_getint(d, "core:missing", 7) == 7;
	iniparser_freedict(d);
	return ok ? 0 : 2;
}
EOF
			cc -I"$SRC/src" -Ibuild "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -l:libiniparser.so.4
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t" "$w/t.ini"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/iniparser/iniparser.h"
			test -f "$ROOT/usr/include/iniparser/dictionary.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion iniparser)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
