local version = ZOI.VERSION or "475"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's source snapshot (SVN r475); the hash matches Arch Linux's
-- sha512sums. Upstream publishes no signature.
local sha512 =
	"b5fce8daf6aa8c8e0adb4c80089b43824b6503cb7d11e0c47c779c57a933b32f0c24722ca3fcf49711199fddcbb92c3fc13876f22418ca1521c7b8e27ba9d409"

-- The ReplayGain analysis library of the Musepack project, as Arch Linux
-- builds it: the shared library, with CMake's policy floor for the
-- snapshot's old minimum version, and the header copied by hand (upstream's
-- CMake installs none). main/libmpcdec's mpcgain tool uses it. The tarball
-- has no licence file: the LGPL notice heads the header, which is staged.
--   main: libreplaygain.so.1
--   dev:  the header and libreplaygain.so

metadata({
	name = "libreplaygain",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to analyse the ReplayGain loudness of audio",
	website = "https://musepack.net/",
	git = "https://svn.musepack.net/libreplaygain",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Musepack Development Team",
		website = "https://musepack.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libreplaygain.so" },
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
			libs = { "libreplaygain.so.1" },
			hints = { dnf = "libreplaygain", pacman = "libreplaygain" },
		},
	},
	tags = { "c", "library", "audio", "replaygain" },
	sources = {
		{
			url = "https://files.musepack.net/source/libreplaygain_r" .. version .. ".tar.gz",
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
					"zoi:@main/libreplaygain",
				},
			},
		},
	},
})

local src = "libreplaygain_r" .. version
local dev_files = { "usr/include", "usr/lib/libreplaygain.so" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	sh.run([[
		rm -f "$ROOT"/usr/lib/libreplaygain.a
		install -Dm644 -t "$ROOT/usr/include/replaygain" "$SRC"/include/replaygain/*.h
	]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/include/replaygain/gain_analysis.h", "gain_analysis.h")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- No upstream tests: a 1 kHz tone analysed through the staged
		-- library gives a finite title gain.
		main = [[
			test -e "$ROOT/usr/lib/libreplaygain.so.1"
			cat > t.c <<'EOF2'
#include <replaygain/gain_analysis.h>
#include <math.h>
static Float_t l[44100], r[44100];
int main(void) {
	for (int i = 0; i < 44100; i++)
		l[i] = r[i] = 10000 * sin(2 * M_PI * 1000 * i / 44100.0);
	if (gain_init_analysis(44100) != INIT_GAIN_ANALYSIS_OK)
		return 1;
	gain_analyze_samples(l, r, 44100, 2);
	Float_t g = gain_get_title();
	return isfinite(g) && g != GAIN_NOT_ENOUGH_SAMPLES ? 0 : 1;
}
EOF2
			cc t.c -o t -I"$SRC/include" -L"$ROOT/usr/lib" -l:libreplaygain.so.1 -lm
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			rm t.c t
		]],
		dev = [[
			test -f "$ROOT/usr/include/replaygain/gain_analysis.h"
			test -L "$ROOT/usr/lib/libreplaygain.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
