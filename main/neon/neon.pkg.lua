local version = ZOI.VERSION or "0.37.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Gentoo's Manifest (SHA512). Arch Linux builds the signed git tag; no
-- detached signature is published for the tarball.
local sha512 =
	"3d3e369b91f2aad336c682f5cc47ec25726409c29bf85ff407ae5ad3a81300fd227df82877efc2a6d461301dafcd3a40ee3556ce803e5e766b18b5dca2d35500"

-- neon, the HTTP/1.1 and WebDAV client library, as Arch Linux builds it:
-- shared, OpenSSL with the system CA bundle, GSSAPI (krb5), expat and zlib,
-- the translations, with upstream's tests. The release tarball carries the
-- built manual pages and HTML manual, so autoreconf and the DocBook build
-- that Arch Linux runs from the git tag are not needed. gst-plugins-bad's
-- neonhttpsrc uses it.
--   main: libneon.so.27 and the translations
--   dev:  the headers, .so link, pkg-config file, neon-config and the API
--         manual pages
--   docs: the HTML manual

metadata({
	name = "neon",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "HTTP/1.1 and WebDAV client library",
	website = "https://notroj.github.io/neon/",
	git = "https://github.com/notroj/neon",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Joe Orton",
		website = "https://notroj.github.io/neon/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "neon-config" },
		docs = {},
	},
	sub_provides = {
		main = { "libneon.so" },
		dev = {},
		docs = {},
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
			libs = { "libneon.so.27" },
			hints = { dnf = "neon", pacman = "neon", apt = "libneon27t64" },
		},
	},
	tags = { "c", "library", "network", "http", "webdav" },
	sources = {
		{
			url = "https://notroj.github.io/neon/neon-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/krb5",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ca-certificates",
					"zoi:@core/expat",
					"zoi:@core/glibc",
					"zoi:@core/krb5",
					"zoi:@core/openssl",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@main/neon",
				},
			},
			docs = {},
		},
	},
})

local src = "neon-" .. version
local dev_files = {
	"usr/bin/neon-config",
	"usr/include",
	"usr/lib/libneon.so",
	"usr/lib/pkgconfig",
	"usr/share/man",
}

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--enable-shared",
			"--disable-static",
			"--with-ssl=openssl",
			"--with-ca-bundle=/etc/ssl/certs/ca-certificates.crt",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/src/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check(); they talk to local
		-- servers they start), then the staged library's features.
		main = [[
			make -C "$SRC" check
			lib="$ROOT/usr/lib/libneon.so.27"
			for n in libssl libgssapi_krb5 libexpat libz; do
				readelf -d "$lib" | grep -q "NEEDED.*$n"
			done
		]],
		dev = [[
			test -f "$ROOT/usr/include/neon/ne_session.h"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/neon-config" --support ssl
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion neon)" = "$VER"
		]],
		docs = [[
			test -d "$ROOT/usr/share/doc/neon-$VER/html"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
