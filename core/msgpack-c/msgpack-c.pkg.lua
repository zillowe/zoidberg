local version = ZOI.VERSION or "7.0.2"
local sha512 = "68c663e8d4777714410d9ecdb12357d81e45e3955a3aaa8e5cb97c7ca37cebee0819931c5294b86f1cd635442a208c24a5bd912710fe19b98a77b236509b8b50"
-- Upstream publishes no signatures; this is GitHub's archive of the c-7.0.2
-- tag, pinned by hash. The hash matches Arch Linux's PKGBUILD (b2).

metadata({
	name = "msgpack-c",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An efficient object serialization library",
	website = "https://msgpack.org/",
	git = "https://github.com/msgpack/msgpack-c",
	license = "BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "FURUHASHI Sadayuki and the msgpack-c contributors",
		website = "https://github.com/msgpack/msgpack-c",
	},
	provides = { "libmsgpack-c.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libmsgpack-c.so.2" },
		hints = { dnf = "msgpack-c", pacman = "msgpack-c" },
	},
	tags = { "c", "library", "msgpack", "serialization" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/msgpack/msgpack-c/archive/c-$VER.tar.gz" \
			-o "msgpack-c-$VER.tar.gz"
		echo "$SHA512  msgpack-c-$VER.tar.gz" | sha512sum -c -
		tar -xf "msgpack-c-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, except that the tests (which
	-- need GoogleTest) are not built, as they are not run here. Arch's
	-- doxygen and graphviz only serve a documentation target that its
	-- package does not build either. The library directory is set to
	-- /usr/lib, which CMake picks on Arch but not on every build host.
	cmd(
		[[
		cd "msgpack-c-c-$VER"
		cmake -S . -B build \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_INSTALL_LIBDIR=lib \
			-DCMAKE_BUILD_TYPE=None \
			-Wno-dev \
			-DBUILD_SHARED_LIBS=ON \
			-DMSGPACK_ENABLE_STATIC=OFF \
			-DMSGPACK_BUILD_EXAMPLES=OFF \
			-DMSGPACK_BUILD_TESTS=OFF
		cmake --build build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "msgpack-c-c-$VER"
		DESTDIR="$ROOT" cmake --install build
	]],
		opts
	)

	zlicense("msgpack-c-c-" .. version .. "/LICENSE_1_0.txt")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libmsgpack-c.so"
		test -e "$ROOT/usr/include/msgpack.h"
	]],
		opts
	)
	return true
end
