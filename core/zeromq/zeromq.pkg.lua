local version = ZOI.VERSION or "4.3.5"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- Upstream's release tarball (Arch Linux builds the git tag). Upstream signs
-- nothing; the hash matches Alpine Linux's APKBUILD (and Gentoo's Manifest).
local sha512 =
	"a71d48aa977ad8941c1609947d8db2679fc7a951e4cd0c3a1127ae026d883c11bd4203cf315de87f95f5031aec459a731aec34e5ce5b667b8d0559b157952541"

-- Needed by libteam's teamd. Built with CMake as Arch Linux builds it
-- (libsodium for CURVE security, GnuTLS for WebSocket TLS, the PGM
-- multicast transports pgm:// and epgm:// on the system OpenPGM
-- (@main/openpgm, found by its pkg-config name openpgm-5.3), the test suite
-- with Arch's exclusions, and the manual pages made with asciidoc and
-- xmlto, which upstream's CMake build does not make), except:
-- - no libbsd: Zoidberg does not have it, and it only supplies strlcpy,
--   which glibc now has;
-- - no HTML reference (Arch installs it through a patched CMake rule).

metadata({
	name = "zeromq",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "High-performance asynchronous messaging library (ZeroMQ, libzmq)",
	website = "https://zeromq.org/",
	git = "https://github.com/zeromq/libzmq",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The ZeroMQ authors",
		website = "https://zeromq.org/",
	},
	provides = { "libzmq.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libzmq.so.5" },
		hints = { dnf = "zeromq", pacman = "zeromq", apt = "libzmq5" },
	},
	tags = { "c++", "library", "messaging", "network" },
	sources = {
		{
			url = "https://github.com/zeromq/libzmq/releases/download/v" .. version .. "/zeromq-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/libsodium",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xmlto",
					"zoi:@main/openpgm:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@core/libsodium",
			"zoi:@main/openpgm",
		},
	},
})

local src = "zeromq-" .. version

function build()
	cmake.configure(src, "build", {
		"-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
		"-DBUILD_SHARED=ON",
		"-DBUILD_STATIC=OFF",
		"-DENABLE_CPACK=OFF",
		"-DBUILD_TESTS=ON",
		"-DWITH_OPENPGM=ON",
		"-DOPENPGM_PKGCONFIG_NAME=openpgm-5.3",
		"-DWITH_LIBBSD=OFF",
		"-DWITH_LIBSODIUM=ON",
		"-DENABLE_CURVE=ON",
		"-DWITH_TLS=ON",
		"-DWITH_DOC=OFF",
		"-Wno-dev",
	})
	cmake.build("build")
	-- As Arch Linux: the manual pages from the AsciiDoc sources.
	sh.run(
		[[
		cd "$SRC/doc"
		for f in ./*.txt; do
			asciidoc -d manpage -b docbook -f asciidoc.conf -azmq_version="$VER" "$f"
			xmlto man "${f%.txt}.xml"
		done
	]],
		{ SRC = src, VER = version }
	)
end

function package()
	cmake.install("build")
	sh.run(
		[[
		install -Dm644 -t "$ROOT/usr/share/man/man3" "$SRC"/doc/*.3
		install -Dm644 -t "$ROOT/usr/share/man/man7" "$SRC"/doc/*.7
		rm -rf "$ROOT/usr/share/zmq"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests, one at a time and without the ones Arch Linux
	-- skips (they need network features build containers lack).
	sh.run([[
		ulimit -n 4096 2>/dev/null || true
		ctest --test-dir build --output-on-failure -j1 \
			-E "test_(diffserv|zmq|ppoll_fd|zmq_poll_fd|connect_rid|heartbeats|radio_dish)"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libzmq
		readelf -d "$ROOT"/usr/lib/libzmq.so.5 | grep -q 'libpgm'
		test -f "$ROOT/usr/share/man/man7/zmq.7"
	]])
	return true
end
