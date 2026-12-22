local version = ZOI.VERSION or "1.9.8"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
local sha512 =
	"126f117ba5d360654cb8128e8c56ef3c2157b1731d7ca5f5ff077dbb0543446741fb8879c8c3c65a71f6669d6ea8b845de3c9d8c446681d0adf054bf3502b9a6"
-- Upstream publishes no source tarball or signature; this is GitHub's
-- archive of the v1.9.8 tag, as Arch Linux uses it, pinned by hash. The hash
-- matches Arch Linux's PKGBUILD (sha512).

-- As Arch Linux builds it, with upstream's tests as Arch runs them.

metadata({
	name = "libgit2",
	repo = "core",
	version = version,
	-- As in Arch Linux, whose earlier libgit2 versions had a larger number.
	epoch = 1,
	revision = "2",
	debug = { sub_package = true },
	description = "A linkable library for Git",
	website = "https://libgit2.org/",
	git = "https://github.com/libgit2/libgit2",
	-- GPLv2 with libgit2's linking exception, whose wording is that of the
	-- GCC runtime library exception 2.0 (Arch Linux names it
	-- LicenseRef-GPL-2.0-only-with-linking-exception).
	license = "GPL-2.0-only WITH GCC-exception-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libgit2 contributors",
		website = "https://github.com/libgit2/libgit2",
	},
	-- libgit2's example command line client, which Arch Linux ships too.
	bins = { "git2" },
	provides = { "libgit2.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgit2.so.1.9" },
		hints = { dnf = "libgit2_1.9", pacman = "libgit2" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "git" },
	sources = {
		{
			url = "https://github.com/libgit2/libgit2/archive/v" .. version .. "/libgit2-v" .. version .. ".tar.gz",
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
					"zoi:@core/libssh2",
					"zoi:@core/llhttp",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libssh2",
			"zoi:@core/llhttp",
			"zoi:@core/openssl",
			"zoi:@core/pcre2",
			"zoi:@core/zlib",
		},
	},
})

local src = "libgit2-" .. version

function build()
	-- Options follow Arch Linux's PKGBUILD: system PCRE2 for regular
	-- expressions, system llhttp for HTTP and libssh2 for SSH; OpenSSL is
	-- the default HTTPS and SHA backend.
	cmake.configure(src, "build", {
		"-DREGEX_BACKEND=pcre2",
		"-DUSE_HTTP_PARSER=llhttp",
		"-DUSE_SSH=ON",
		"-Wno-dev",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/README.md")
	zlicense(src .. "/COPYING")
end

-- The tests Arch Linux leaves out: they need the internet or resources
-- that do not exist, or expect the vendored http-parser's behaviour rather
-- than llhttp's.
local ignored_tests = {
	"auth_clone",
	"invasive",
	"online",
	"network_url_parse__hostname_implied_root_empty_port",
	"network_url_parse__hostname_empty_port",
	"network_url_parse__ipv4_implied_root_empty_port",
	"network_url_parse__ipv4_empty_port",
	"network_url_parse__ipv6_implied_root_empty_port",
	"network_url_parse__ipv6_empty_port",
	"proxy",
	"proxy_auto_not_detected",
	"ssh",
}

function test()
	-- Upstream's tests, as Arch Linux runs them; then the staged git2
	-- command line hashes a blob as git does.
	cmake.test("build", { "-E", table.concat(ignored_tests, "|") })
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		g="$ROOT/usr/bin/git2"
		"$g" --version
		test -f "$ROOT/usr/lib/pkgconfig/libgit2.pc"
		w="$(mktemp -d "$PWD/libgit2-test.XXXXXX")"
		cd "$w"
		printf 'hello\n' > hello
		test "$("$g" hash-object hello)" = ce013625030ba8dba906f756967f9e9ca394464a
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
