local version = ZOI.VERSION or "1.31.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Gentoo's Manifest. Arch
-- Linux builds the same release from the git tag. Upstream signs nothing.
local sha512 =
	"0833efc59e9093dd398a54640d858b01a830ef7adfb40321c1e0ed0afa004500fc1259cc66bc49c5263935adeda0a3bfe658de538eefd66888685a71f731c484"

-- As Arch Linux builds it: libpkcs11-helper with the OpenSSL, GnuTLS and
-- NSS crypto engines, and Arch Linux's patch (upstream's, after 1.31.0:
-- certificate expiry through ASN1_TIME_to_tm, which OpenSSL 4 needs). The
-- release tarball ships configure, so autoreconf is not run (Arch Linux
-- runs it on the git checkout). Upstream's tests need a PKCS#11 provider:
-- test() checks the staged library instead. QCA's PKCS#11 plugin
-- (@main/kde/qca-qt6:pkcs11) uses it.
--   main: libpkcs11-helper.so.1 and its manual page
--   dev:  the headers, the .so link, the pkg-config file and the autoconf
--         macro

metadata({
	name = "pkcs11-helper",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library that simplifies the interaction with PKCS#11 providers",
	website = "https://github.com/OpenSC/pkcs11-helper",
	git = "https://github.com/OpenSC/pkcs11-helper",
	license = "BSD-3-Clause OR GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alon Bar-Lev and the OpenSC Project",
		website = "https://github.com/OpenSC/pkcs11-helper",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libpkcs11-helper.so" },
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
			libs = { "libpkcs11-helper.so.1" },
			hints = { dnf = "pkcs11-helper", pacman = "pkcs11-helper", apt = "libpkcs11-helper1t64" },
		},
	},
	tags = { "c", "library", "pkcs11", "smartcard", "crypto" },
	sources = {
		{
			url = "https://github.com/OpenSC/pkcs11-helper/releases/download/pkcs11-helper-"
				.. version
				.. "/pkcs11-helper-"
				.. version
				.. ".tar.bz2",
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
					"zoi:@core/gnutls",
					"zoi:@core/make",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openssl",
				},
			},
			dev = {
				required = {
					"zoi:@main/pkcs11-helper",
				},
			},
		},
	},
})

local src = "pkcs11-helper-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libpkcs11-helper.so",
	"usr/lib/pkgconfig",
	"usr/share/aclocal",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	-- The license texts go to the license directory instead (as Arch Linux).
	sh.run([[rm -rf "$ROOT/usr/share/doc"]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.BSD")
	zlicense(src .. "/COPYING.GPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library exports the API and links the three crypto
		-- engines Arch Linux builds.
		main = [[
			lib="$ROOT/usr/lib/libpkcs11-helper.so.1"
			test -e "$lib"
			nm -D "$lib" | grep -q ' T pkcs11h_initialize$'
			nm -D "$lib" | grep -q ' T pkcs11h_openssl_createSession$'
			for l in libcrypto libgnutls libnss3; do readelf -d "$lib" | grep -q "$l"; done
			ls "$ROOT"/usr/share/man/man8/pkcs11-helper-1.8* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/pkcs11-helper-1.0/pkcs11h-core.h"
			test -f "$ROOT/usr/share/aclocal/pkcs11-helper-1.m4"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libpkcs11-helper-1)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
