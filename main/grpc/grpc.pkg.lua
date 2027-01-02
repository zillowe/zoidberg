local version = ZOI.VERSION or "1.86.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Alpine Linux's APKBUILD
-- and Gentoo's Manifest (sha512). Arch Linux builds the git tag; upstream
-- signs nothing.
local sha512 =
	"529b29f42060bc82df9eaf3631b41be0f563d311cd8da7ec96bd57a6ca67bfa8db46217fc3beca949a92243ca80c5e5f825f0c26c8920699b7969473ffc2ff51"
-- The grpc-proto submodule (the .proto files gRPC builds its health,
-- reflection and channelz services from; not in the tag's archive since
-- 1.85), at the commit the tag pins; the hash matches Alpine Linux's
-- APKBUILD (sha512).
local proto_rev = "dd549fc4ed04b60b0fdd3866b82ef0a7c87c6e4f"
local proto_sha512 =
	"0ef851d29d6a39e2dee16c7b5b6ae12bbac0199a45be82cdb73105684fb9543f61ca439bf52cc7982c98ff186d85a53e4814bce08236735f97e4c6c9610d9bda"
-- Protocol Buffers' sources, the same version as @main/protobuf, for Arch
-- Linux's workaround (grpc/grpc#41755: gRPC still includes protobuf
-- headers that 34.0 stopped installing); GitHub's archive, the sha256 in
-- Arch Linux's PKGBUILD.
local protobuf_version = "37.1"
local protobuf_sha256 = "8925a1372fbf57fdacf5968eb957f8f0812b25bbe4a683021cee06ce1073fad7"

-- gRPC, the RPC framework, as Arch Linux's grpc package builds it: the C
-- core and C++ libraries (shared, C++17) against the system Abseil,
-- c-ares, OpenSSL, protobuf, RE2 and zlib, with systemd support, and the
-- protoc code generator plugins (C++, C#, Node, Objective-C, PHP, Python,
-- Ruby). Arch Linux's other packages from the same tree stay off: the
-- Python (grpcio, grpcio-tools) and PHP extensions, and grpc-cli (built
-- only with the C++ test tree, which needs the googletest submodule; Arch
-- runs none of those tests). test() serves and calls a generated service
-- over a Unix socket instead.
-- Note: open-vm-tools' containerinfo plugin would use it, but also needs
-- containerd's and gogo-protobuf's .proto sources (not packaged).
--   main:    libgrpc, libgrpc++ and the other libraries, roots.pem
--   plugins: grpc_cpp_plugin and the other protoc plugins
--   dev:     the headers, .so links, CMake and pkg-config files

metadata({
	name = "grpc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "High performance, open source, general RPC framework",
	website = "https://grpc.io/",
	git = "https://github.com/grpc/grpc",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The gRPC authors",
		website = "https://grpc.io/",
	},
	sub_packages = { "main", "plugins", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		plugins = {
			"grpc_cpp_plugin",
			"grpc_csharp_plugin",
			"grpc_node_plugin",
			"grpc_objective_c_plugin",
			"grpc_php_plugin",
			"grpc_python_plugin",
			"grpc_ruby_plugin",
		},
		dev = {},
	},
	sub_provides = {
		main = { "libgrpc.so", "libgrpc++.so", "libgpr.so", "libupb.so", "libaddress_sorting.so" },
		plugins = {},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" },
		timeout = "5h",
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "grpc", pacman = "grpc", apt = "libgrpc++1.51t64" },
		},
		plugins = {
			commands = { "grpc_cpp_plugin" },
			hints = { dnf = "grpc-plugins", pacman = "grpc", apt = "protobuf-compiler-grpc" },
		},
	},
	tags = { "c++", "library", "rpc", "networking", "protobuf" },
	sources = {
		{
			url = "https://github.com/grpc/grpc/archive/v" .. version .. "/grpc-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/grpc/grpc-proto/archive/" .. proto_rev .. ".tar.gz",
			name = "grpc-proto-" .. proto_rev .. ".tar.gz",
			sha512 = proto_sha512,
		},
		{
			url = "https://github.com/protocolbuffers/protobuf/archive/v"
				.. protobuf_version
				.. "/protobuf-"
				.. protobuf_version
				.. ".tar.gz",
			sha256 = protobuf_sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/c-ares",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd:libs",
					"zoi:@core/zlib",
					"zoi:@main/abseil-cpp:dev",
					"zoi:@main/protobuf",
					"zoi:@main/protobuf:dev",
					"zoi:@main/re2:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/c-ares",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/openssl",
					"zoi:@core/systemd:libs",
					"zoi:@core/zlib",
					"zoi:@main/abseil-cpp",
					"zoi:@main/protobuf",
					"zoi:@main/re2",
				},
			},
			plugins = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/grpc",
					"zoi:@main/protobuf",
				},
			},
			dev = {
				required = {
					"zoi:@main/abseil-cpp:dev",
					"zoi:@main/grpc",
					"zoi:@main/grpc:plugins",
					"zoi:@main/protobuf:dev",
					"zoi:@main/re2:dev",
				},
			},
		},
	},
})

local src = "grpc-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/*.so",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
}
local plugin_files = { "usr/bin" }

function prepare()
	-- The grpc-proto submodule in place, as Alpine Linux does. OpenSSL 4
	-- returns a const name (upstream's 0c12becd38).
	once.run("prepared", function()
		sh.run(
			[[
			rm -rf "$SRC/third_party/grpc-proto"
			mv "grpc-proto-$REV" "$SRC/third_party/grpc-proto"
			f="$SRC/src/core/tsi/ssl_transport_security_utils.cc"
			grep -qF 'X509_NAME* subject_name = X509_get_subject_name(cert);' "$f"
			sed -i 's/X509_NAME\* subject_name = X509_get_subject_name(cert);/auto* subject_name = X509_get_subject_name(cert);/' "$f"
		]],
			{ SRC = src, REV = proto_rev }
		)
	end)
end

function build()
	-- Arch Linux's build() for the C/C++ tree; nothing is downloaded.
	once.run("built", function()
		sh.run(
			[[
			export CXXFLAGS="${CXXFLAGS:-} -isystem$PWD/protobuf-$PBVER/src"
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_BUILD_TYPE=None \
				-DCMAKE_CXX_FLAGS="$CXXFLAGS -DNDEBUG -trigraphs -Wno-attributes -Wno-deprecated-declarations -Wno-return-type -Wno-non-virtual-dtor" \
				-DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_CXX_STANDARD=17 \
				-DBUILD_SHARED_LIBS=ON \
				-DgRPC_INSTALL=ON \
				-DgRPC_BUILD_TESTS=OFF \
				-DgRPC_BUILD_CODEGEN=ON \
				-DgRPC_DOWNLOAD_ARCHIVES=OFF \
				-DgRPC_ZLIB_PROVIDER=package \
				-DgRPC_CARES_PROVIDER=package \
				-DgRPC_RE2_PROVIDER=package \
				-DgRPC_SSL_PROVIDER=package \
				-DgRPC_PROTOBUF_PROVIDER=package \
				-DgRPC_ABSL_PROVIDER=package \
				-DgRPC_USE_PROTO_LITE=OFF \
				-DgRPC_USE_SYSTEMD=ON \
				-DgRPC_BUILD_GRPC_CPP_PLUGIN=ON \
				-DgRPC_BUILD_GRPC_CSHARP_PLUGIN=ON \
				-DgRPC_BUILD_GRPC_NODE_PLUGIN=ON \
				-DgRPC_BUILD_GRPC_OBJECTIVE_C_PLUGIN=ON \
				-DgRPC_BUILD_GRPC_PHP_PLUGIN=ON \
				-DgRPC_BUILD_GRPC_PYTHON_PLUGIN=ON \
				-DgRPC_BUILD_GRPC_RUBY_PLUGIN=ON
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src, PBVER = protobuf_version }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(plugin_files)
	elseif sub == "plugins" then
		files.keep(plugin_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- A service generated with the built grpc_cpp_plugin, served and
		-- called over a Unix socket through the installed libraries (the
		-- build tree's CMake package and headers).
		main = [[
			test -e "$(ls "$ROOT"/usr/lib/libgrpc++.so.* | head -n 1)"
			readelf -d "$(ls "$ROOT"/usr/lib/libgrpc.so.* | head -n 1)" | grep -q 'libcares'
			readelf -d "$(ls "$ROOT"/usr/lib/libgrpc.so.* | head -n 1)" | grep -q 'libssl'
			stage="$PWD/grpc-stage"
			rm -rf "$stage"
			DESTDIR="$stage" cmake --install build >/dev/null
			t="$(mktemp -d)"
			cat > "$t/twice.proto" <<'EOF'
syntax = "proto3";
package zoi;
message N { int32 v = 1; }
service Twice { rpc Do(N) returns (N); }
EOF
			cat > "$t/t.cpp" <<'EOF'
#include <grpcpp/grpcpp.h>
#include "twice.grpc.pb.h"
class S final : public zoi::Twice::Service {
	grpc::Status Do(grpc::ServerContext *, const zoi::N *in, zoi::N *out) override {
		out->set_v(2 * in->v());
		return grpc::Status::OK;
	}
};
int main(int, char **argv) {
	std::string addr = std::string("unix:") + argv[1];
	S s;
	grpc::ServerBuilder b;
	b.AddListeningPort(addr, grpc::InsecureServerCredentials());
	b.RegisterService(&s);
	auto server = b.BuildAndStart();
	auto stub = zoi::Twice::NewStub(grpc::CreateChannel(addr, grpc::InsecureChannelCredentials()));
	grpc::ClientContext ctx;
	zoi::N in, out;
	in.set_v(21);
	grpc::Status st = stub->Do(&ctx, in, &out);
	server->Shutdown();
	return st.ok() && out.v() == 42 ? 0 : 1;
}
EOF
			cat > "$t/CMakeLists.txt" <<'EOF'
cmake_minimum_required(VERSION 3.16)
project(probe CXX)
set(CMAKE_CXX_STANDARD 17)
find_package(gRPC CONFIG REQUIRED)
find_package(Protobuf CONFIG REQUIRED)
add_custom_command(
	OUTPUT twice.pb.cc twice.grpc.pb.cc
	COMMAND protobuf::protoc --cpp_out=. --grpc_out=.
		--plugin=protoc-gen-grpc=$<TARGET_FILE:gRPC::grpc_cpp_plugin>
		-I ${CMAKE_SOURCE_DIR} ${CMAKE_SOURCE_DIR}/twice.proto
	DEPENDS twice.proto)
add_executable(probe t.cpp twice.pb.cc twice.grpc.pb.cc)
target_include_directories(probe PRIVATE ${CMAKE_BINARY_DIR})
target_link_libraries(probe PRIVATE gRPC::grpc++)
EOF
			export LD_LIBRARY_PATH="$stage/usr/lib"
			cmake -S "$t" -B "$t/b" -G Ninja -DCMAKE_PREFIX_PATH="$stage/usr"
			cmake --build "$t/b"
			"$t/b/probe" "$t/sock"
			rm -rf "$t" "$stage"
		]],
		plugins = [[
			for p in cpp csharp node objective_c php python ruby; do
				test -x "$ROOT/usr/bin/grpc_${p}_plugin"
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/grpcpp/grpcpp.h"
			test -f "$ROOT/usr/lib/cmake/grpc/gRPCConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion grpc++)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
