local version = ZOI.VERSION or "1.17.0"
local sha512 = "8df117055d19ff21c9c9951881c7bdf27cc0866ea3a4aa0614b2c3939cedceab94ac9abaa63dc4312b51562b27d708cb2f014c68c603fd1c1051d3ed5c1c3087"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.

metadata({
	name = "spdlog",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Very fast, header-only/compiled, C++ logging library",
	website = "https://github.com/gabime/spdlog",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gabi Melman",
		website = "https://github.com/gabime/spdlog",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libspdlog.so.1.17" },
		hints = { dnf = "spdlog", pacman = "spdlog" },
	},
	provides = { "libspdlog.so" },
	tags = { "cpp", "library", "logging" },
	sources = {
		{
			url = "https://github.com/gabime/spdlog/archive/v" .. version .. "/spdlog-" .. version .. ".tar.gz",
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
					"zoi:@core/fmt",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					-- upstream's tests
					"zoi:@main/catch2",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fmt",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TOP = "spdlog-" .. version } }

function prepare()
	cmd(
		[[
		# Arch Linux's patches, from patches/.
		patch -d "$TOP" -Np1 -i "$PKGLUADIR/patches/0001-fmt-external.patch"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		# As Arch Linux (with the system fmt, and the tests against the
		# system Catch2).
		cmake -S "$TOP" -B build -DSPDLOG_BUILD_BENCH=OFF -DSPDLOG_FMT_EXTERNAL=ON \
			-DSPDLOG_BUILD_SHARED=ON -DSPDLOG_BUILD_TESTS=ON -DCMAKE_BUILD_TYPE=None \
			-DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -Wno-dev
		cmake --build build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		DESTDIR="$ROOT" cmake --install build
	]],
		opts
	)
	zlicense("spdlog-" .. version .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check()); then a program built against
	-- the staged library (with the system fmt, as built) logs through a
	-- stream sink with a pattern.
	cmd(
		[[
		cmake --build build --target test
		test -e "$ROOT/usr/lib/libspdlog.so"
		w="$(mktemp -d "$PWD/spdlog-test.XXXXXX")"
		cat > "$w/t.cpp" <<'CPP'
#include <memory>
#include <sstream>
#include <spdlog/spdlog.h>
#include <spdlog/sinks/ostream_sink.h>
int main()
{
	std::ostringstream out;
	auto sink = std::make_shared<spdlog::sinks::ostream_sink_mt>(out);
	spdlog::logger log("zoi", sink);
	log.set_pattern("%n %l %v");
	log.info("version {}.{}", 1, 36);
	log.debug("hidden");
	log.flush();
	return out.str() == "zoi info version 1.36\n" ? 0 : 1;
}
CPP
		g++ -std=c++17 -DSPDLOG_COMPILED_LIB -DSPDLOG_FMT_EXTERNAL -I"$ROOT/usr/include" \
			"$w/t.cpp" -o "$w/t" -L"$ROOT/usr/lib" -lspdlog -lfmt
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
		rm -rf "$w"
	]],
		opts
	)
	return true
end
