local version = ZOI.VERSION or "0.1.3"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's release
-- tarball (SourceForge). Upstream publishes no signature.
local sha512 =
	"f4883ed298d5650399283238aac3dbe78d605b988246bea51fa343d4a8ce5ce97c6e143f6c3f50a3ff81795d9c19e7a07217c586d4020f6ced102aceac46aaa8"

-- As Arch Linux builds it (CMake, shared, OpenMP, PFFFT, the libsamplerate
-- compatible libsoxr-lsr, no examples), with upstream's tests. One
-- difference: Arch Linux also enables FFmpeg's FFT (WITH_AVFFT), which
-- would make libsoxr link libavcodec while core/ffmpeg links libsoxr; it
-- stays off (PFFFT and the built-in FFT remain).
-- core/ffmpeg links it (--enable-libsoxr).

metadata({
	name = "libsoxr",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "SoX resampler library",
	website = "https://sourceforge.net/projects/soxr/",
	git = "https://git.code.sf.net/p/soxr/code",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rob Sykes",
		website = "https://sourceforge.net/projects/soxr/",
	},
	-- main: libsoxr.so.0 and libsoxr-lsr.so.0
	-- dev: the headers, .so links and pkg-config files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libsoxr.so", "libsoxr-lsr.so" },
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
			libs = { "libsoxr.so.0" },
			hints = { dnf = "soxr", pacman = "libsoxr", apt = "libsoxr0" },
		},
	},
	tags = { "c", "library", "audio", "dsp", "resampler" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/soxr/soxr-" .. version .. "-Source.tar.xz",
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
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/libsoxr",
				},
			},
		},
	},
})

local src = "soxr-" .. version .. "-Source"

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DBUILD_EXAMPLES=OFF -DBUILD_SHARED_LIBS=ON \
				-DWITH_AVFFT=OFF -DWITH_LSR_BINDINGS=ON -DWITH_OPENMP=ON -DWITH_PFFFT=ON \
				-DCMAKE_POLICY_VERSION_MINIMUM=3.5
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Arch
	-- Linux, without the installed documentation copies).
	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	files.remove({ "usr/share/doc" })
	if sub == "main" then
		files.keep({ "usr/lib/libsoxr.so.*", "usr/lib/libsoxr-lsr.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libsoxr.so", "usr/lib/libsoxr-lsr.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENCE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (resampling accuracy at many rates).
		main = [[
			ctest --test-dir build --output-on-failure
			test -e "$ROOT/usr/lib/libsoxr.so.0"
			test -e "$ROOT/usr/lib/libsoxr-lsr.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/soxr.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion soxr)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
