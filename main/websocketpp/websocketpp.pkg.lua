local version = ZOI.VERSION or "0.8.2"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Arch Linux's
-- PKGBUILD and Gentoo's Manifest (sha512). Upstream publishes no tarball
-- of its own and signs nothing.
local sha512 =
	"b2afc63edb69ce81a3a6c06b3d857b3e8820f0e22300ac32bb20ab30ff07bd58bd5ada3e526ed8ab52de934e0e3a26cad2118b0e68ecf3e5e9e8d7101348fd06"

-- WebSocket++, the header-only C++ WebSocket client and server library,
-- with Gentoo's patch set (patches/, as Gentoo's websocketpp-0.8.2-r1
-- applies it, in its order): the asio 1.87 compatibility patch Arch Linux
-- also carries (io_service and friends are gone from asio 1.33 on, so
-- programs using the standalone @main/asio need it; upstream PR 1164),
-- upstream's C++20 and CMake 4 fixes, and Gentoo's CMake install path and
-- test fixes. The headers in /usr/include/websocketpp and the CMake
-- package (websocketpp::websocketpp). obs-studio's obs-websocket builds
-- with it. Not built: upstream's tests and examples, which need Boost (not
-- packaged; Arch Linux runs them). test() builds a server endpoint on the
-- standalone asio instead.

metadata({
	name = "websocketpp",
	repo = "main",
	version = version,
	revision = "1",
	description = "C++/Asio based WebSocket client/server library",
	website = "https://www.zaphoyd.com/websocketpp/",
	git = "https://github.com/zaphoyd/websocketpp",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Peter Thorson",
		website = "https://www.zaphoyd.com/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/include/websocketpp/server.hpp" },
		hints = { dnf = "websocketpp-devel", pacman = "websocketpp", apt = "libwebsocketpp-dev" },
	},
	tags = { "c++", "library", "header-only", "websocket", "networking" },
	sources = {
		{
			url = "https://github.com/zaphoyd/websocketpp/archive/" .. version .. "/websocketpp-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		optional = {
			"zoi:@main/asio: the standalone asio transport (ASIO_STANDALONE)",
			"zoi:@core/openssl: the TLS socket component",
		},
	},
	test = {
		required = {
			"zoi:@core/gcc",
			"zoi:@main/asio",
		},
	},
})

local src = "websocketpp-" .. version

function prepare()
	sh.run(
		[[
		cd "$SRC"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
	]],
		{ SRC = src }
	)
end

function build()
	cmake.configure(src, "build", {
		"-DENABLE_CPP11=ON",
		"-DBUILD_TESTS=OFF",
		"-DBUILD_EXAMPLES=OFF",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
	zdoc(src .. "/readme.md")
end

function test()
	-- A server endpoint on the standalone asio, from the staged headers:
	-- it listens on a free port, and stops.
	sh.run([=[
		test -f "$ROOT/usr/lib/cmake/websocketpp/websocketpp-config.cmake"
		w="$(mktemp -d "$PWD/websocketpp-test.XXXXXX")"
		cat > "$w/t.cc" <<'EOF'
#define ASIO_STANDALONE
#include <websocketpp/config/asio_no_tls.hpp>
#include <websocketpp/server.hpp>
typedef websocketpp::server<websocketpp::config::asio> server;
int main() {
	server s;
	s.clear_access_channels(websocketpp::log::alevel::all);
	s.init_asio();
	s.set_reuse_addr(true);
	s.listen(asio::ip::tcp::endpoint(asio::ip::address_v4::loopback(), 0));
	s.start_accept();
	s.stop_listening();
	s.run();
	return 0;
}
EOF
		g++ -std=c++17 -I"$ROOT/usr/include" -o "$w/t" "$w/t.cc" -lpthread
		"$w/t"
		rm -rf "$w"
	]=])
	return true
end
