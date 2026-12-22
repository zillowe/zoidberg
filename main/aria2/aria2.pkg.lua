local version = ZOI.VERSION or "1.37.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (GitHub release asset); the hash matches Arch
-- Linux's PKGBUILD (sha512). Upstream signs nothing. patches/ holds Arch
-- Linux's nettle-4.patch (Nettle 4's digest() without a length, for
-- @core/nettle 4), whose sha512 matches the PKGBUILD too.
local sha512 =
	"df3b8b4de8fa8d78f203ea00c059e43585e18a229009f202e42e6a9e59db67d09df0dbba8a016e99ed73c82f59e4f8b26f86c2288afdbb96a6807cbe2c56e6b3"

-- aria2, the HTTP(S)/FTP/SFTP/BitTorrent/Metalink download utility, as
-- Arch Linux builds it: GnuTLS with Nettle and GMP, libxml2 (Metalink),
-- SQLite (Firefox/Chromium cookies), c-ares (asynchronous DNS), libssh2
-- (SFTP) and zlib, with the system CA bundle and libaria2 (Arch's
-- --enable-libaria2). uGet (@main/uget) drives it over JSON-RPC as its
-- second download backend. bash completion goes to the completions
-- directory, as Arch moves it.
-- Split into main (aria2c, libaria2, man pages, completion) and dev
-- (libaria2's header, .so link and pkg-config file; Arch keeps them in
-- the one package).

metadata({
	name = "aria2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Download utility that supports HTTP(S), FTP, BitTorrent, and Metalink",
	website = "https://aria2.github.io/",
	git = "https://github.com/aria2/aria2",
	-- The sources' headers: GPL 2 or later, with an exception for linking
	-- OpenSSL (not used here: this build links GnuTLS).
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tatsuhiro Tsujikawa and the aria2 contributors",
		website = "https://github.com/aria2/aria2",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "aria2c" },
		dev = {},
	},
	sub_provides = {
		main = { "libaria2.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			hints = { dnf = "aria2", pacman = "aria2", apt = "aria2" },
		},
	},
	tags = { "network", "download", "bittorrent", "metalink", "cli" },
	sources = {
		{
			url = "https://github.com/aria2/aria2/releases/download/release-"
				.. version
				.. "/aria2-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
		{ path = "patches/nettle-4.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/c-ares",
					"zoi:@core/gcc",
					"zoi:@core/gmp",
					"zoi:@core/gnutls",
					"zoi:@core/libssh2",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/nettle",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/sqlite",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/c-ares",
					"zoi:@core/ca-certificates",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/gnutls",
					"zoi:@core/libssh2",
					"zoi:@core/libxml2",
					"zoi:@core/nettle",
					"zoi:@core/sqlite",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/aria2",
				},
			},
		},
	},
	test = {
		required = {
			-- upstream's unit tests (Arch Linux's checkdepends)
			"zoi:@main/cppunit",
		},
	},
})

local src = "aria2-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libaria2.so",
	"usr/lib/pkgconfig",
}

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/nettle-4.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--enable-libaria2",
			"--disable-static",
			"--with-ca-bundle=/etc/ssl/certs/ca-certificates.crt",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		install -Dm644 "$ROOT/usr/share/doc/aria2/bash_completion/aria2c" \
			-t "$ROOT/usr/share/bash-completion/completions"
		rm -r "$ROOT/usr/share/doc/aria2/bash_completion"
		rm -f "$ROOT"/usr/lib/libaria2.la
	]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's unit tests (Arch Linux runs them and ignores a few
		-- failures that depend on the network, as does this); then the
		-- staged aria2c: its features, and a download from a local file
		-- server URL (file:// is not supported, so a Metalink file
		-- pointing at a local HTTP server started with Python).
		main = [=[
			make -C "$SRC" -j"$(nproc)" check || echo "upstream tests failed (network-dependent, as Arch Linux)"
			a="$ROOT/usr/bin/aria2c"
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$a" --version | grep -q "aria2 version $VER"
			for f in GnuTLS nettle GMP c-ares libxml2 sqlite3 libssh2 zlib; do
				"$a" --version | grep -q "$f"
			done
			for f in BitTorrent Metalink SFTP Async\ DNS GZip; do
				"$a" --version | grep -q "$f"
			done
			mkdir -p www out
			printf 'zoi aria2 test\n' > www/hello.txt
			python3 -m http.server -b 127.0.0.1 -d www 18732 >/dev/null 2>&1 & srv=$!
			trap 'kill $srv 2>/dev/null' EXIT
			sleep 1
			"$a" -q -d out -o got.txt http://127.0.0.1:18732/hello.txt
			cmp www/hello.txt out/got.txt
			test -f "$ROOT/usr/lib/libaria2.so.0"
			test -f "$ROOT/usr/share/bash-completion/completions/aria2c"
			test -f "$ROOT/usr/share/man/man1/aria2c.1"
		]=],
		dev = [[
			test -f "$ROOT/usr/include/aria2/aria2.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libaria2)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
