local version = ZOI.VERSION or "26.4.29"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- MariaDB's release tarball of Galera from its archive (published with
-- the MariaDB 11.8 releases; the same file is under every server series
-- that ships 26.4.29, 13.1.2 included). The hash is upstream's published
-- sha512sums.txt for it (Fedora's sources file has the same), and the
-- tarball is checked against its signature by MariaDB's release signing
-- key (Arch Linux's validpgpkeys, the copy @main/mariadb uses). Arch Linux
-- builds the signed git tag. The tarball includes the wsrep-API
-- submodule.
local sha512 =
	"d973e006a169fbc3f6c99c218e033aa90abf006c19903255287076d4e55643153a24b5ddf0262f404e79521f5d2a67029cad73aca07d6c3c742804a5b3e5562b"
local signing_key = "177F4010FE56CA3336300305F1656F24C74CD1D8"

-- Galera 4, the write set replication (wsrep) provider that turns MariaDB
-- servers (@main/mariadb, wsrep_provider=/usr/lib/galera/libgalera_smm.so)
-- into a synchronous multi-master cluster, and garbd, the Galera
-- arbitrator. As Arch Linux builds it: CMake with SSL, the system Boost
-- (program_options for garbd) and the system Asio (@main/asio; the bundled
-- copy's headers are deleted so the build cannot fall back to it), the
-- library in /usr/lib/galera with a link in /usr/lib, and upstream's unit
-- tests (Check) run in test() as Arch's check(). Unlike Arch Linux:
--   - garbd's manual page is installed;
--   - it does not depend on the MariaDB server (as Fedora): garbd runs
--     without one, and @main/mariadb names Galera as optional. The State
--     Snapshot Transfer tools (rsync, socat) are optional, as on Arch.
-- Left out, as Arch: upstream's garb.service, garb.cnf and garb-systemd
-- wrapper (its unit runs garbd as the shared "nobody" user).

metadata({
	name = "galera",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Write set replication (WSREP) provider for MariaDB cluster",
	website = "https://mariadb.com/docs/galera-cluster",
	git = "https://github.com/MariaDB/galera",
	-- GPL-2.0-only with an exception permitting linking with OpenSSL
	-- (COPYING); Asio is the system's.
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Codership Oy and MariaDB",
		website = "https://galeracluster.com/",
	},
	bins = { "garbd" },
	provides = { "libgalera_smm.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "garbd" },
		hints = { dnf = "galera", pacman = "galera", apt = "galera-4" },
	},
	tags = { "database", "mariadb", "replication", "cluster", "c++" },
	sources = {
		{
			url = "https://archive.mariadb.org/mariadb-11.8/galera-"
				.. version
				.. "/src/galera-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/check",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@main/asio",
					"zoi:@main/boost:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			-- garbd's program_options.
			"zoi:@main/boost",
		},
		optional = {
			"zoi:@core/rsync: State Snapshot Transfers with rsync",
			"zoi:@main/socat: State Snapshot Transfers with mariabackup",
		},
	},
})

local src = "galera-" .. version

function prepare()
	once.run("prepared", function()
		-- The bundled Asio's headers go, so the build uses @main/asio (its
		-- license file stays: upstream's install step copies it).
		sh.run(
			[[
			rm -r "$SRC/asio/asio" "$SRC/asio/asio.hpp"
			test -f "$SRC/asio/LICENSE_1_0.txt"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DINSTALL_LIBDIR=lib/galera",
			"-DINSTALL_DOCDIR=share/doc/galera",
			"-DINSTALL_GARBD=bin",
			"-DINSTALL_MANPAGE=share/man/man8",
			"-DINSTALL_GARBD_SYSTEMD=share/galera/unused",
			"-DINSTALL_GARBD_SERVICE=share/galera/unused",
			"-DINSTALL_GARBD_CONFIGURATION=share/galera/unused",
		})
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	sh.run([[
		# garb.service, garb.cnf and garb-systemd (not installed, as Arch),
		# and the bundled Asio's license (Asio is @main/asio).
		rm -r "$ROOT/usr/share/galera"
		rm "$ROOT/usr/share/doc/galera/LICENSE.asio"
		ln -s galera/libgalera_smm.so "$ROOT/usr/lib/libgalera_smm.so"
		install -Dm644 -t "$ROOT/usr/share/doc/galera" "$SRC/scripts/packages/README"
		install -Dm644 "$SRC/scripts/mysql/README" "$ROOT/usr/share/doc/galera/mysql/README"
	]], { SRC = src })
	zlicense(src .. "/COPYING")
end

function test()
	sh.run(
		[[
		# Upstream's unit tests (Check), as Arch Linux runs them.
		ctest --test-dir build --output-on-failure -j"$(nproc)"
		# The provider loads and reports its wsrep interface, garbd runs,
		# and the system Asio was used.
		lib="$ROOT/usr/lib/galera/libgalera_smm.so"
		test -L "$ROOT/usr/lib/libgalera_smm.so"
		readelf -Ws --dyn-syms "$lib" | grep -q ' wsrep_loader$'
		readelf -d "$lib" | grep -q 'libssl\.so'
		"$ROOT/usr/bin/garbd" --version 2>&1 | grep -q "$VER"
		test -f "$ROOT/usr/share/man/man8/garbd.8"
		grep -q '^HAVE_SYSTEM_ASIO_HPP:INTERNAL=1$' build/CMakeCache.txt
		grep -q '^ASIO_VERSION_OK:INTERNAL=1$' build/CMakeCache.txt
	]],
		{ VER = version }
	)
	return true
end
