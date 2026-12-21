local version = ZOI.VERSION or "3.8.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file
-- (sha512). GNOME publishes no signature for it (Arch Linux builds the git
-- tag, unsigned).
local sha512 =
	"34c23058bb66c7ed88152bdd38d65553c7b066b03bbb080bb746f691fb1b38daad6fdf6e16cc3d7ca18dcd7f115a5fb146f0a0b56bdca306a35e1f9cec6dfe1d"
local series = version:match("^(%d+%.%d+)")

-- HTTP client and server library, as Arch Linux builds it: HTTP/2
-- (nghttp2), Brotli and Zstandard content decoding, GSSAPI (Kerberos)
-- authentication, the public suffix list (libpsl), the cookie and HSTS
-- databases (SQLite), sysprof capture, the introspection data, the Vala API
-- and the API reference (gi-docgen); the Autobahn tests are off, as Arch
-- Linux. NTLM single sign-on goes through Samba's ntlm_auth, as Arch Linux:
-- the build finds it in @main/samba (its path is compiled in) and Samba is
-- an optional runtime dependency (plain NTLM authentication works
-- without it). The tests that
-- need Apache with PHP or Python's quart are skipped by upstream when those
-- are missing (neither is packaged); the rest run in test().
-- Split into main (libsoup-3.0, its translations and the typelib), dev
-- (headers, .so link, pkg-config file, GIR and vapi) and docs (Arch's
-- libsoup3-docs).

metadata({
	name = "libsoup3",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "HTTP client and server library for GNOME",
	website = "https://libsoup.gnome.org/",
	git = "https://gitlab.gnome.org/GNOME/libsoup",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Patrick Griffis, Carlos Garcia Campos and the libsoup contributors",
		website = "https://libsoup.gnome.org/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libsoup-3.0.so" },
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
			libs = { "libsoup-3.0.so.0" },
			hints = { dnf = "libsoup3", pacman = "libsoup3", apt = "libsoup-3.0-0" },
		},
	},
	tags = { "c", "library", "http", "network", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/libsoup/" .. series .. "/libsoup-" .. version .. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/libsoup/" .. series .. "/libsoup-" .. version .. ".tar.xz",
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
					"zoi:@core/brotli:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/krb5",
					"zoi:@core/libnghttp2",
					"zoi:@core/libpsl",
					"zoi:@core/libsysprof-capture",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- upstream's HTTP/2 test server
					"zoi:@core/python",
					"zoi:@core/sqlite",
					"zoi:@core/vala",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					-- TLS for upstream's tests.
					"zoi:@main/glib-networking",
					-- ntlm_auth, whose path is compiled in.
					"zoi:@main/samba",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/brotli:libs",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/krb5",
					"zoi:@core/libnghttp2",
					"zoi:@core/libpsl",
					"zoi:@core/sqlite",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/glib-networking",
				},
				optional = {
					"zoi:@main/samba:Windows domain single sign-on (ntlm_auth)",
				},
			},
			dev = {
				required = {
					-- its .pc file requires brotli's
					"zoi:@core/brotli:dev",
					"zoi:@core/glib2:devel",
					"zoi:@main/libsoup3",
				},
			},
			docs = {},
		},
	},
})

local src = "libsoup-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libsoup-3.0.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dautobahn=disabled",
			"-Dgssapi=enabled",
			"-Dntlm=enabled",
			"-Dntlm_auth=/usr/bin/ntlm_auth",
			"-Dbrotli=enabled",
			"-Dzstd=enabled",
			"-Dintrospection=enabled",
			"-Dvapi=enabled",
			"-Ddocs=enabled",
			"-Dsysprof=enabled",
			"-Dtests=true",
			"-Dinstalled_tests=false",
			"-Dfuzzing=disabled",
			"-Dpkcs11_tests=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check(), with unbuffered Python
		-- for the HTTP/2 test server), then the staged library.
		main = [[
			PYTHONUNBUFFERED=1 meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libsoup-3.0.so.0"
			for lib in libnghttp2 libpsl libsqlite3 libbrotlidec libgssapi_krb5 libzstd; do
				readelf -d "$ROOT/usr/lib/libsoup-3.0.so.0" | grep -q "$lib"
			done
			test -s "$ROOT/usr/lib/girepository-1.0/Soup-3.0.typelib"
			grep -aqF '/usr/bin/ntlm_auth' "$ROOT/usr/lib/libsoup-3.0.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libsoup-3.0/libsoup/soup.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libsoup-3.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Soup-3.0.gir"
			test -f "$ROOT/usr/share/vala/vapi/libsoup-3.0.vapi"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/libsoup-3.0/index.html >/dev/null]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
