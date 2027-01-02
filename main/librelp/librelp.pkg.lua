local version = ZOI.VERSION or "2.0.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball, unsigned; the sha256 is the one published with
-- the release, the sha512 was made from a file that matches it. Older ones
-- have known security problems (CVE-2026-151663, CVE-2026-146709).
local sha512 =
	"4eb78b1387b03275eb402873b58b75a374ea297496ca9c4f69782973cf841974d6ed27f7591dd25b70862f7a126b922a04a1a8cc7f1022abc4c59d9d83ed5438"
local sha256 = "9fd469a4cc97aee5ceb1664fdbae6bd83a68bbee607ddbde7217385a03b6a822"

-- RELP, a protocol that hands over log messages without losing any, for
-- rsyslog's imrelp and omrelp modules. TLS with OpenSSL and GnuTLS, as
-- Fedora.

metadata({
	name = "librelp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Reliable Event Logging Protocol library",
	website = "https://www.rsyslog.com/librelp/",
	git = "https://github.com/rsyslog/librelp",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rainer Gerhards, Adiscon GmbH",
		website = "https://www.rsyslog.com/",
	},
	provides = { "librelp.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "librelp.so.0" },
		hints = { dnf = "librelp", apt = "librelp0" },
	},
	tags = { "c", "library", "logging", "networking" },
	sources = {
		{
			url = "https://github.com/rsyslog/librelp/releases/download/v"
				.. version
				.. "/librelp-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/python",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			"zoi:@core/openssl",
		},
	},
})

local src = "librelp-" .. version

function build()
	autotools.configure(src, {
		"--disable-static",
		"--enable-tls",
		"--enable-tls-openssl",
		"--enable-valgrind=no",
	})
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING.ASL20")
end

function test()
	-- Two of upstream's tests, which send messages on localhost; others
	-- fail in containers (Alpine Linux runs none).
	sh.run([[
		make -j1 -C "$SRC/tests" check TESTS="basic.sh long-msg.sh" || { cat "$SRC/tests/test-suite.log"; exit 1; }
		test -e "$ROOT/usr/lib/librelp.so.0"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" relp
	]], { SRC = src })
	return true
end
