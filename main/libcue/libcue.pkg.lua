local version = ZOI.VERSION or "2.4.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Fedora's sources file
-- (SHA512). Arch Linux builds the git tag. Upstream publishes no signature.
local sha512 =
	"c080905dda6dd3f7d8b548bd134bffb58a7a18850b6b66500b3f25bac6235d297e9c87418b6ccc56a84a2b8d1d9a465fe94898e082f1d3665cd41735d4161b1c"

-- As Arch Linux builds it: the shared library (its cue sheet parser made
-- with bison and flex), with upstream's tests. localsearch reads CUE sheets
-- with it and main/libmpcdec's mpcchap tool uses it.
--   main: libcue.so.2
--   dev:  the header, libcue.so and the pkg-config file

metadata({
	name = "libcue",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for parsing CUE sheets",
	website = "https://github.com/lipnitsk/libcue",
	git = "https://github.com/lipnitsk/libcue",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jochen Keil and the libcue contributors",
		website = "https://github.com/lipnitsk/libcue",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libcue.so" },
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
			libs = { "libcue.so.2" },
			hints = { dnf = "libcue", pacman = "libcue", apt = "libcue2" },
		},
	},
	tags = { "c", "library", "audio", "cue" },
	sources = {
		{
			url = "https://github.com/lipnitsk/libcue/archive/v" .. version .. "/libcue-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/cmake",
					"zoi:@core/flex",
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
					"zoi:@main/libcue",
				},
			},
		},
	},
})

local src = "libcue-" .. version
local dev_files = { "usr/include", "usr/lib/libcue.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_SHARED_LIBS=ON",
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
		-- Upstream's tests (as Arch Linux's check()), then a CUE sheet
		-- parsed through the staged library.
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libcue.so.2"
			cat > t.cue <<'EOF'
FILE "a.wav" WAVE
  TRACK 01 AUDIO
    TITLE "One"
    INDEX 01 00:00:00
  TRACK 02 AUDIO
    TITLE "Two"
    INDEX 01 01:00:00
EOF
			cat > t.c <<'EOF'
#include <libcue.h>
#include <stdio.h>
int main(void) {
	FILE *f = fopen("t.cue", "r");
	Cd *cd = cue_parse_file(f);
	return cd && cd_get_ntrack(cd) == 2 ? 0 : 1;
}
EOF
			cc t.c -o t -I"$SRC" -L"$ROOT/usr/lib" -l:libcue.so.2
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t t.cue
		]],
		dev = [[
			test -f "$ROOT/usr/include/libcue.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libcue)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
