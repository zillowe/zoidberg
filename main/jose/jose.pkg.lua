local version = ZOI.VERSION or "16"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, with the digest GitHub shows for it (sha256).
local sha256 = "fb05fb52c2d5fb06fba75bac95d75a7da90b28099fe3193fddbd2f9e0f63820c"

-- José: JSON Object Signing and Encryption (RFC 7515 to 7520) as a C library
-- and the jose tool. SSSD signs in to identity providers with it.

metadata({
	name = "jose",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library and tool for JSON Object Signing and Encryption (JOSE)",
	website = "https://github.com/latchset/jose",
	git = "https://github.com/latchset/jose",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Nathaniel McCallum and the latchset developers",
		website = "https://github.com/latchset/jose",
	},
	bins = { "jose" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "jose" },
		libs = { "libjose.so.0" },
		hints = { dnf = "jose", pacman = "jose", apt = "jose" },
	},
	tags = { "c", "cli", "library", "crypto", "json" },
	sources = {
		{
			url = "https://github.com/latchset/jose/releases/download/v" .. version .. "/jose-" .. version .. ".tar.xz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/gcc",
					"zoi:@core/jansson",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					-- The command tests compare JSON with it.
					"zoi:@main/jq",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/jansson",
			"zoi:@core/openssl",
			"zoi:@core/zlib",
		},
	},
})

local src = "jose-" .. version

function build()
	once.run("built", function()
		-- A new compiler's warnings do not stop the build.
		meson.setup(src, "build", { "-Dwerror=false" })
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	meson.test("build")
	sh.run([[
		test -e "$ROOT/usr/lib/libjose.so.0"
		test -f "$ROOT/usr/include/jose/jose.h"
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" jose
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/jose" jwk gen -i '{"alg":"ES256"}' | grep -q '"kty"'
	]])
	return true
end
