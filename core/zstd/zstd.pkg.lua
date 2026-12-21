local version = ZOI.VERSION or "1.6.0"
local sha512 = "1f0cff634c27ab066621ceeed359479f7e8a7dfe70f23076c04adb03271704b89293f9f78f7ce94485e969bcb04270c2700eaeb12b3dd32ba957c000236b3c32"
-- Release signing key (Zstandard Release Signing Key), from upstream's published keys.
local signing_key = "4EF4AC63455FC9F4545D9B7DEF8FE99528B52FFD"

metadata({
	name = "zstd",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Zstandard - Fast real-time compression algorithm",
	website = "https://facebook.github.io/zstd/",
	license = "BSD-3-Clause AND GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Meta Platforms",
		website = "https://meta.com",
	},
	bins = { "zstd", "unzstd", "zstdcat", "zstdmt", "zstdgrep", "zstdless" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's libzstd stands in for this one.
	compat = {
		libs = { "libzstd.so.1" },
		hints = { dnf = "libzstd", apt = "libzstd1", pacman = "zstd", zypper = "libzstd1" },
	},
	tags = { "c", "library", "cli", "compression" },
	sources = {
		{
			url = "https://github.com/facebook/zstd/releases/download/v" .. version .. "/zstd-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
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
					"zoi:@core/lz4",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/xz",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/lz4",
			"zoi:@core/xz",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "zstd-$VER"
		# As Arch Linux: the tests link the shared library.
		sed '/if(ZSTD_BUILD_TESTS AND NOT ZSTD_BUILD_STATIC)/,/endif()/d' \
			-i build/cmake/CMakeModules/ZstdBuild.cmake
		sed 's/libzstd_static/libzstd_shared/g' -i build/cmake/tests/CMakeLists.txt
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "zstd-$VER"

		export CFLAGS="${CFLAGS} -ffat-lto-objects"
		export CXXFLAGS="${CXXFLAGS} -ffat-lto-objects"

		cmake -S build/cmake -B build -G Ninja \
			-DCMAKE_BUILD_TYPE=Release \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_LIBDIR=lib \
			-DBUILD_SHARED_LIBS=ON \
			-DZSTD_ZLIB_SUPPORT=ON \
			-DZSTD_LZMA_SUPPORT=ON \
			-DZSTD_LZ4_SUPPORT=ON \
			-DZSTD_BUILD_CONTRIB=ON \
			-DZSTD_BUILD_STATIC=OFF \
			-DZSTD_BUILD_SHARED=ON \
			-DZSTD_BUILD_TESTS=ON \
			-DZSTD_PROGRAMS_LINK_SHARED=ON

		cmake --build build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		mkdir -p "$ROOT"

		DESTDIR="$ROOT" cmake --install "zstd-$VER/build"
	]],
		opts
	)

	-- Dual-licensed: BSD-3-Clause (LICENSE) or GPL-2.0-only (COPYING).
	zlicense("zstd-" .. version .. "/LICENSE")
	zlicense("zstd-" .. version .. "/COPYING")
end

function test()
	-- Upstream's tests (built, not installed), as Arch Linux's check() runs
	-- them; then the staged zstd round-trips data in its own format with
	-- an integrity test, and through the gzip, xz and lz4 formats it is
	-- built to handle.
	cmd(
		[[
		LD_LIBRARY_PATH="$PWD/zstd-$VER/build/lib" ctest -VV --test-dir "zstd-$VER/build"
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		Z="$ROOT/usr/bin/zstd"
		"$Z" --version | grep -qF "v$VER"
		w="$(mktemp -d "$PWD/zstd-test.XXXXXX")"
		seq 1 50000 > "$w/data"
		"$Z" -q -19 "$w/data" -o "$w/data.zst"
		"$Z" -q -t "$w/data.zst"
		"$Z" -q -dc "$w/data.zst" | cmp - "$w/data"
		for f in gzip xz lz4; do
			"$Z" -q --format="$f" -c "$w/data" | "$Z" -q -d --format="$f" -c | cmp - "$w/data"
		done
		rm -rf "$w"
	]],
		opts
	)
	return true
end
