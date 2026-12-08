local version = ZOI.VERSION or "2.1.13"
local sha512 = "5c7a1b9f48087258f49653ecb4ce24d7015a9ef4015ad6ffa910a101d5bd37c657c26fc948eaae30c4abeb54d1cda33290878161bd73bb50e4e85f7dc667c36d"
-- Release signing key (Nick Mathewson), one of those Arch Linux lists. The
-- hash matches Gentoo's Manifest (sha512) and Arch's PKGBUILD (sha256).
local signing_key = "2133BC600AB133E1D826D173FE43009C4607B1FB"

metadata({
	name = "libevent",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Event notification library",
	website = "https://libevent.org/",
	git = "https://github.com/libevent/libevent",
	license = "BSD-3-Clause-Modification",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Niels Provos, Nick Mathewson and the libevent contributors",
		website = "https://libevent.org/",
	},
	bins = { "event_rpcgen.py" },
	provides = {
		"libevent-2.1.so",
		"libevent_core-2.1.so",
		"libevent_extra-2.1.so",
		"libevent_openssl-2.1.so",
		"libevent_pthreads-2.1.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = {
			"libevent-2.1.so.7",
			"libevent_core-2.1.so.7",
			"libevent_extra-2.1.so.7",
			"libevent_openssl-2.1.so.7",
			"libevent_pthreads-2.1.so.7",
		},
		hints = { dnf = "libevent", pacman = "libevent" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "event-loop", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/openssl",
		},
		optional = {
			"zoi:@core/python: event_rpcgen.py",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "libevent-" .. version .. "-stable.tar.gz"
	cmd(
		[[
		base="https://github.com/libevent/libevent/releases/download/release-$VER-stable"
		curl -sSfL --retry 3 --retry-all-errors "$base/libevent-$VER-stable.tar.gz" -o "libevent-$VER-stable.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/libevent-$VER-stable.tar.gz.asc" -o "libevent-$VER-stable.tar.gz.asc"
		echo "$SHA512  libevent-$VER-stable.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- Upstream commit f5ad737, which Arch Linux applies: the CMake build
	-- defines EVENT__SIZEOF_TIME_T in event-config.h, as autotools does
	-- (needed by programs such as Thunderbird built against it).
	cmd(
		[[
		tar -xf "libevent-$VER-stable.tar.gz"
		patch -d "libevent-$VER-stable" -Np1 -i "$PKGLUADIR/patches/0001-EVENT__SIZEOF_TIME_T.patch"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, except that the Doxygen API
	-- reference is not generated: Arch moves it to a separate libevent-docs
	-- package, which is not packaged here. Arch's regression tests (run
	-- with ctest) are not run: they are timing-sensitive and need loopback
	-- networking, and Arch already has to exclude several flaky ones.
	cmd(
		[[
		cmake -B build -S "libevent-$VER-stable" -G Ninja \
			-DCMAKE_BUILD_TYPE=None \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
			-DCMAKE_SKIP_INSTALL_RPATH=TRUE \
			-DEVENT__DISABLE_REGRESS=ON \
			-DEVENT__DOXYGEN=OFF \
			-DEVENT__LIBRARY_TYPE=SHARED
		cmake --build build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		DESTDIR="$ROOT" cmake --install build
		rm -rf "$ROOT/usr/share/doc"
	]],
		opts
	)

	zlicense("libevent-" .. version .. "-stable/LICENSE")
end

function test()
	cmd(
		[[
		for lib in libevent libevent_core libevent_extra libevent_openssl libevent_pthreads; do
			test -e "$ROOT/usr/lib/$lib-2.1.so.7"
			test -e "$ROOT/usr/lib/$lib.so"
		done
	]],
		opts
	)
	return true
end
