local version = ZOI.VERSION or "1.38.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge, the download think-async.com
-- links); the hash matches Gentoo's Manifest (sha512). Arch Linux builds
-- the git tag of 1.39.0, for which nobody publishes a tarball hash;
-- releases are not signed.
local sha512 =
	"8eeb5c13eaa38d61ae227cba6d20980ca3f2d82bf0d9d70460eb11ad4d60d5c81b883cc4be38c42ef45777790524e718b4093e6c24b107ae6e71e277c38495a8"

-- Asio, the header-only C++ library for asynchronous network and
-- low-level I/O, standalone (without Boost: ASIO_STANDALONE), as Arch
-- Linux packages it: the headers in /usr/include and asio.pc. The
-- tarball's generated configure is used as shipped (Arch Linux runs
-- autoreconf on its git checkout). With upstream's unit tests, built
-- standalone (Arch Linux builds them against Boost, not packaged).
-- obs-studio's obs-websocket uses it with @main/websocketpp.

metadata({
	name = "asio",
	repo = "main",
	version = version,
	revision = "1",
	description = "Cross-platform C++ library for asynchronous network I/O",
	website = "https://think-async.com/Asio/",
	git = "https://github.com/chriskohlhoff/asio",
	license = "BSL-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Christopher M. Kohlhoff",
		website = "https://think-async.com/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/include/asio.hpp" },
		hints = { dnf = "asio-devel", pacman = "asio", apt = "libasio-dev" },
	},
	tags = { "c++", "library", "header-only", "networking", "async" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/asio/asio/asio-" .. version .. ".tar.bz2",
				"https://distfiles.gentoo.org/distfiles/b4/asio-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					-- the SSL unit tests
					"zoi:@core/openssl",
				},
			},
		},
	},
	runtime = {
		optional = {
			"zoi:@core/openssl: asio::ssl",
		},
	},
	test = {
		required = {
			"zoi:@core/gcc",
			"zoi:@core/make",
			"zoi:@core/openssl",
			"zoi:@core/pkgconf",
		},
	},
})

local src = "asio-" .. version

function build()
	autotools.configure(src, { "--without-boost" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSE_1_0.txt")
end

function test()
	-- Upstream's unit tests (Arch Linux's check()), then a program built
	-- from the staged headers resolves and connects to a local acceptor.
	autotools.check(src)
	sh.run([=[
		test -f "$ROOT/usr/include/asio/version.hpp"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/share/pkgconfig" asio
		w="$(mktemp -d "$PWD/asio-test.XXXXXX")"
		cat > "$w/t.cc" <<'EOF'
#include <asio.hpp>
int main() {
	asio::io_context io;
	asio::ip::tcp::acceptor a(io, asio::ip::tcp::endpoint(asio::ip::address_v4::loopback(), 0));
	asio::ip::tcp::socket c(io), s(io);
	bool accepted = false;
	a.async_accept(s, [&](const asio::error_code &e) { accepted = !e; });
	c.async_connect(a.local_endpoint(), [](const asio::error_code &) {});
	io.run();
	return accepted ? 0 : 1;
}
EOF
		g++ -std=c++17 -I"$ROOT/usr/include" -o "$w/t" "$w/t.cc" -lpthread
		"$w/t"
		rm -rf "$w"
	]=])
	return true
end
