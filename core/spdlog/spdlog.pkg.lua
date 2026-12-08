local version = ZOI.VERSION or "1.17.0"
local sha512 = "8df117055d19ff21c9c9951881c7bdf27cc0866ea3a4aa0614b2c3939cedceab94ac9abaa63dc4312b51562b27d708cb2f014c68c603fd1c1051d3ed5c1c3087"
-- Upstream publishes no signature; this is GitHub's archive of the tag. The
-- hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.

metadata({
	name = "spdlog",
	repo = "core",
	version = version,
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/fmt",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "spdlog-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://github.com/gabime/spdlog/archive/v$VER/spdlog-$VER.tar.gz" -o "spdlog-$VER.tar.gz"
		echo "$SHA512  spdlog-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd(
		[[
		tar -xf "spdlog-$VER.tar.gz"
		# Arch Linux's patches, from patches/.
		patch -d "$TOP" -Np1 -i "$PKGLUADIR/patches/0001-fmt-external.patch"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		# As Arch Linux (with the system fmt), without the tests.
		cmake -S "$TOP" -B build -DSPDLOG_BUILD_BENCH=OFF -DSPDLOG_FMT_EXTERNAL=ON \
			-DSPDLOG_BUILD_SHARED=ON -DSPDLOG_BUILD_TESTS=OFF -DCMAKE_BUILD_TYPE=None \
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
	cmd(
		[[
		test -e "$ROOT/usr/lib/libspdlog.so"
	]],
		opts
	)
	return true
end
