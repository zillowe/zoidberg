local version = ZOI.VERSION or "1.5.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.5.0 tag, as Arch Linux builds it; the hash
-- matches Arch Linux's PKGBUILD (sha512). Upstream does not sign it.
local sha512 =
	"d3072f590212d40010fa7946e000ac9fe927c9058fcda518c14275c7a217207db644d44a124398873d3875bb5f1f8e52dbeccfbc4b4c003e8e35fd83486fc343"

-- Cap'n Proto, the serialization and RPC system (sequoia-sq's key store
-- talks to its server over it; its build compiles the schemas with capnp),
-- built as Arch Linux builds it with CMake: shared libraries, fibers (C++20
-- coroutines), OpenSSL (kj-tls) and zlib (kj-gzip). Upstream's tests run in
-- test().
-- Split into main (the libraries and the capnp, capnpc-c++ and
-- capnpc-capnp tools) and dev (headers, .so links, pkg-config and CMake
-- files).

metadata({
	name = "capnproto",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cap'n Proto serialization/RPC system",
	website = "https://capnproto.org/",
	git = "https://github.com/capnproto/capnproto",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sandstorm Development Group, Cloudflare and the Cap'n Proto contributors",
		website = "https://capnproto.org/",
	},
	-- main: the libraries (libcapnp*.so.1.5.0, libkj*.so.1.5.0) and tools
	-- dev: the headers, the unversioned .so links, pkg-config and CMake files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "capnp", "capnpc", "capnpc-c++", "capnpc-capnp" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libcapnp.so",
			"libcapnp-json.so",
			"libcapnp-rpc.so",
			"libcapnp-websocket.so",
			"libcapnpc.so",
			"libkj-async.so",
			"libkj-gzip.so",
			"libkj-http.so",
			"libkj-test.so",
			"libkj-tls.so",
			"libkj.so",
		},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "capnp" },
			libs = { "libcapnp.so." .. version },
			hints = { dnf = "capnproto", pacman = "capnproto", apt = "capnproto" },
		},
		dev = {
			hints = { dnf = "capnproto-devel", pacman = "capnproto", apt = "libcapnp-dev" },
		},
	},
	tags = { "c++", "library", "serialization", "rpc" },
	sources = {
		{
			url = "https://github.com/capnproto/capnproto/archive/v" .. version .. ".tar.gz",
			name = "capnproto-" .. version .. ".tar.gz",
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
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/openssl",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/capnproto",
				},
			},
		},
	},
})

local src = "capnproto-" .. version

function prepare()
	once.run("prepared", function()
		-- Upstream's new test certificates: OpenSSL 4.1 no longer takes the
		-- host name from the subject.
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-tls-test-subjectAltName.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- Coroutine support (fibers) needs C++20, as Arch Linux sets it.
		sh.run(
			[[
			export CXXFLAGS="${CXXFLAGS:-} -std=c++20"
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None \
				-DBUILD_SHARED_LIBS=ON -DWITH_FIBERS=ON -DWITH_OPENSSL=ON -DWITH_ZLIB=ON \
				-Wno-dev
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.keep({ "usr/bin", "usr/lib/lib*.so." .. version })
		sh.run(
			[[install -Dm644 -t "$ROOT/usr/share/doc/capnproto" "$SRC/CONTRIBUTORS" "$SRC/README.md"]],
			{ SRC = src }
		)
	elseif sub == "dev" then
		files.keep({
			"usr/include",
			"usr/lib/libcapnp*.so",
			"usr/lib/libkj*.so",
			"usr/lib/pkgconfig",
			"usr/lib/cmake",
		})
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged capnp: it compiles a schema to
		-- C++ and encodes a message from text and decodes it back.
		main = [[
			ctest --test-dir build --output-on-failure -j"$(nproc)"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			T="$(mktemp -d "$PWD/capnp-test.XXXXXX")"
			C="$ROOT/usr/bin/capnp"
			"$C" --version | grep -qF "$VER"
			printf '@0xd508eebdc2dc42b8;\nstruct Zoi { name @0 :Text; }\n' > "$T/zoi.capnp"
			"$C" compile --src-prefix="$T" \
				-o"$ROOT/usr/bin/capnpc-c++:$T" "$T/zoi.capnp"
			test -s "$T/zoi.capnp.h"
			printf '(name = "zoidberg")' | "$C" convert text:binary "$T/zoi.capnp" Zoi \
				| "$C" convert binary:text "$T/zoi.capnp" Zoi | grep -qF zoidberg
			rm -rf "$T"
		]],
		dev = [[
			test -f "$ROOT/usr/include/capnp/message.h"
			test -f "$ROOT/usr/lib/cmake/CapnProto/CapnProtoConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion capnp)" = "$VER"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
