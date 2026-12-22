local version = ZOI.VERSION or "3.14.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest. Arch
-- Linux checks the signature, but the Botan Distribution Key
-- (621DAF6411E1851C4CF9A2E16211EBF1EFBADFBC) is bound only with SHA-1,
-- which Zoi rejects: pinned by hash.
-- Botan 3's soname carries its minor version (libbotan-3.so.14).
local soname_minor = version:match("^%d+%.(%d+)")
local sha512 =
	"8c7b12aaebef328cf4923ebe0ab83be52a5194d942886c47022e8feff00cacb4f1924225cd6b32447c172b08ff60cd7b517179ebd64a14bcb44aabdc00b41749"

-- Arch Linux's botan (Botan 3): the library with bzip2, LZMA, zlib and
-- SQLite support and getrandom(), the botan command and the Python
-- binding (botan3.py), built with the build flags of the environment
-- (configure.py takes CXXFLAGS and LDFLAGS from it); the static library is
-- not built (Arch Linux removes it). With Boost (main/boost), as Arch
-- Linux: the botan command has the commands Boost.Asio provides (the TLS
-- proxy and server, the HTTP client). Boost.Asio is header-only, so Boost
-- is needed only to build (and by programs using Botan's asio stream
-- header). Upstream's test suite runs, as Arch Linux runs it. QCA's Botan
-- plugin (@main/kde/qca-qt6:botan) uses it.
--   main: libbotan-3, the botan command and the Python binding
--   dev:  the headers, the .so link, the pkg-config file and CMake files

metadata({
	name = "botan",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Crypto library written in C++",
	website = "https://botan.randombit.net/",
	git = "https://github.com/randombit/botan",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jack Lloyd and the Botan contributors",
		website = "https://botan.randombit.net/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "botan" },
		dev = {},
	},
	sub_provides = {
		main = { "libbotan-3.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- Hundreds of algorithm modules, then the whole test suite.
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
		timeout = "5h",
	},
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libbotan-3.so." .. soname_minor },
			commands = { "botan" },
			hints = { dnf = "botan3", pacman = "botan", apt = "botan" },
		},
	},
	tags = { "c++", "library", "crypto", "tls", "cli" },
	sources = {
		{
			url = "https://botan.randombit.net/releases/Botan-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@core/sqlite",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/boost:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/sqlite",
					"zoi:@core/xz",
					"zoi:@core/zlib",
				},
				optional = {
					"zoi:@core/python: for the Python binding (botan3.py)",
				},
			},
			dev = {
				required = {
					"zoi:@main/botan",
				},
				optional = {
					"zoi:@main/boost:dev: for Botan's Boost.Asio TLS stream (botan/asio_stream.h)",
				},
			},
		},
	},
})

local src = "Botan-" .. version
local dev_files = { "usr/include", "usr/lib/libbotan-3.so", "usr/lib/pkgconfig", "usr/lib/cmake" }

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			python3 ./configure.py \
				--prefix=/usr \
				--disable-static-library \
				--with-bzip2 \
				--with-lzma \
				--with-zlib \
				--with-sqlite3 \
				--with-boost \
				--with-os-feature=getrandom
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/license.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test suite (as Arch Linux runs it), then the staged
		-- command and Python binding.
		main = [[
			(cd "$SRC" && LD_LIBRARY_PATH="$PWD" ./botan-test --test-threads="$(nproc)")
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test "$("$ROOT/usr/bin/botan" version)" = "$VER"
			printf abc > botan-test.txt
			"$ROOT/usr/bin/botan" hash --algo=SHA-256 botan-test.txt \
				| grep -qi '^ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
			# The Boost.Asio commands.
			"$ROOT/usr/bin/botan" help | grep -q 'tls_proxy'
			"$ROOT/usr/bin/botan" help | grep -q 'tls_http_server'
			for l in libbz2 liblzma libz libsqlite3; do
				readelf -d "$ROOT/usr/lib/libbotan-3.so.$MINOR" | grep -q "$l"
			done
			PYTHONPATH="$(echo "$ROOT"/usr/lib/python3*/site-packages)" \
				python3 -c 'import botan3, sys; sys.exit(botan3.version_string().find(sys.argv[1]) < 0)' "$VER"
		]],
		dev = [[
			test -f "$ROOT/usr/include/botan-3/botan/version.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion botan-3)" = "$VER"
			test -f "$ROOT/usr/lib/cmake/Botan-$VER/botan-config.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version, MINOR = soname_minor })
	end
	return true
end
