local version = ZOI.VERSION or "1.6.2"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Alpine Linux's sha512sums.
-- Arch Linux builds the git tag. Upstream publishes no signature.
local sha512 =
	"91d47ba733641065aa9aef30fe2825354bd76c07e74e3d8ac291b04b0d3dea31a7d80256736d0d8b627d596bae72dddc2252c8ec79931599571e989de9792a8d"

-- As Arch Linux builds it: libchromaprint with FFmpeg's FFT (AVTX, which
-- the build picks when FFmpeg is there), and the fpcalc tool (FFmpeg
-- decoding), with upstream's tests built against @core/gtest through Arch
-- Linux's chromaprint-use-system-gtest.patch (patches/, from its
-- repository; it replaces the copy bundled in src/3rdparty). test()
-- runs them and fingerprints a generated signal with fpcalc. main has the
-- library and fpcalc; dev the header, .so link and pkg-config file.
--
-- Build cycle: the library (its FFT) and fpcalc link @core/ffmpeg, and
-- ffmpeg's chromaprint muxer links this package. The very first build
-- must break it on ffmpeg's side: build ffmpeg without
-- --enable-chromaprint (and without @main/chromaprint in its
-- dependencies), then this recipe, then ffmpeg as is (see @core/ffmpeg).

metadata({
	name = "chromaprint",
	repo = "main",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Library and tool for extracting AcoustID audio fingerprints",
	website = "https://acoustid.org/chromaprint",
	git = "https://github.com/acoustid/chromaprint",
	license = "LGPL-2.1-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Lukáš Lalinský",
		website = "https://acoustid.org/",
	},
	-- main: libchromaprint.so.1 and fpcalc
	-- dev: the header, libchromaprint.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fpcalc" },
		dev = {},
	},
	sub_provides = {
		main = { "libchromaprint.so" },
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
			libs = { "libchromaprint.so.1" },
			hints = { dnf = "libchromaprint", pacman = "chromaprint", apt = "libchromaprint1" },
		},
	},
	tags = {
		"c++",
		"cli",
		"library",
		"audio",
		"fingerprint",
	},
	sources = {
		{
			url = "https://github.com/acoustid/chromaprint/archive/v" .. version .. "/chromaprint-" .. version .. ".tar.gz",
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
					-- AVTX FFT and fpcalc (see the build cycle at the top)
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/gcc",
					-- upstream's tests
					"zoi:@core/gtest:dev",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/chromaprint",
				},
			},
		},
	},
})

local src = "chromaprint-" .. version
local dev_files = { "usr/include", "usr/lib/libchromaprint.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/chromaprint-use-system-gtest.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DFFT_LIB=avtx",
			"-DBUILD_TESTS=ON",
			"-DBUILD_TOOLS=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		sh.run([[install -Dm644 "$SRC/NEWS.txt" "$SRC/README.md" -t "$ROOT/usr/share/doc/chromaprint"]], { SRC = src })
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then fpcalc on a
		-- generated signal.
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libchromaprint.so.1"
			python3 - <<'EOF'
import math, struct, wave
with wave.open("t.wav", "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(44100)
    w.writeframes(b"".join(struct.pack("<h", int(9000 * math.sin(i / 7) * math.sin(i / 3001))) for i in range(44100 * 10)))
EOF
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/fpcalc" t.wav | grep -q '^FINGERPRINT='
			rm t.wav
		]],
		dev = [[
			test -f "$ROOT/usr/include/chromaprint.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libchromaprint)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
