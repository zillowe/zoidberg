local version = ZOI.VERSION or "1.2.6"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Fedora's sources file and
-- Gentoo's Manifest. Arch Linux builds the git tag. Upstream publishes no
-- signature.
local sha512 =
	"ab188c6d32cd14613119258313a8a3fb1167b55501c9f5b6d3ba738d674bc58f24ac3034c23d9730ed8dc3e95a23619bfb81719e4c79807a9a16c1a5b3423582"

-- As Arch Linux builds it: the shared library only, with CMake's policy
-- floor for the release's old minimum version. main has libebur128; dev the
-- header, .so link and pkg-config file. Upstream's tests need the EBU's
-- loudness test set (a separate download), so test() measures a generated
-- tone instead.

metadata({
	name = "libebur128",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library implementing the EBU R 128 loudness normalisation standard",
	website = "https://github.com/jiixyj/libebur128",
	git = "https://github.com/jiixyj/libebur128",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jan Kokemüller",
		website = "https://github.com/jiixyj/libebur128",
	},
	-- main: libebur128.so.1
	-- dev: the header, libebur128.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libebur128.so" },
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
			libs = { "libebur128.so.1" },
			hints = { dnf = "libebur128", pacman = "libebur128", apt = "libebur128-1" },
		},
	},
	tags = {
		"c",
		"library",
		"audio",
		"loudness",
	},
	sources = {
		{
			url = "https://github.com/jiixyj/libebur128/archive/v" .. version .. "/libebur128-" .. version .. ".tar.gz",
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
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libebur128",
				},
			},
		},
	},
})

local src = "libebur128-" .. version
local dev_files = { "usr/include", "usr/lib/libebur128.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DBUILD_STATIC_LIBS=OFF",
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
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

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A 1 kHz sine at -20 dBFS (stereo) measures -20 LUFS within a
		-- tolerance.
		main = [[
			test -e "$ROOT/usr/lib/libebur128.so.1"
			cat > t.c <<'EOF'
#include <ebur128.h>
#include <math.h>
#include <stdio.h>
int main(void) {
	ebur128_state *st = ebur128_init(2, 48000, EBUR128_MODE_I);
	static double buf[48000 * 2];
	double amp = pow(10.0, -20.0 / 20.0), l;
	for (int s = 0; s < 5; s++) {
		for (int i = 0; i < 48000; i++)
			buf[2 * i] = buf[2 * i + 1] = amp * sin(2 * M_PI * 1000 * i / 48000.0);
		ebur128_add_frames_double(st, buf, 48000);
	}
	ebur128_loudness_global(st, &l);
	printf("%f\n", l);
	return fabs(l + 20.0) < 1.0 ? 0 : 1;
}
EOF
			cc t.c -o t -I"$SRC/ebur128" -L"$ROOT/usr/lib" -l:libebur128.so.1 -lm
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/ebur128.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libebur128)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
