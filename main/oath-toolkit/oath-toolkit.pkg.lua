local version = ZOI.VERSION or "2.6.15"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature, made with
-- Simon Josefsson's key, the one Arch Linux lists.
local sha512 =
	"9e202840215610629d32453b0b9dcedf12e36fa04b6ad84ad3c71f6fca23c34c96c4688c40e34fa7f30f985adef94208e074ff793a946a4fe28496649e5776f5"
-- Simon Josefsson (listed by Arch Linux).
local signing_keys = { "B1D2BD1375BECB784CF4F8C4D73CF638C53C06BE" }

-- The OATH Toolkit, as Arch Linux builds it: liboath and oathtool (HOTP
-- and TOTP one-time passwords), the pam_oath PAM module, and libpskc with
-- pskctool (Portable Symmetric Key Container files, signed and verified
-- through xmlsec), with Arch's patch for xmlsec 1.3.13 (patches/).
-- OpenConnect (@main/openconnect) reads PSKC token files with libpskc.
-- Upstream's tests run in test(); as Arch Linux, failures there do not
-- stop the build.
--   main: oathtool, pskctool, liboath, libpskc and pam_oath
--   dev:  headers, .so links, pkg-config files and the API references
--         (section 3 manual pages and gtk-doc, prebuilt in the tarball)

metadata({
	name = "oath-toolkit",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "OATH one-time password toolkit",
	website = "https://oath-toolkit.codeberg.page/",
	git = "https://codeberg.org/oath-toolkit/oath-toolkit",
	license = "GPL-3.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon Josefsson and the OATH Toolkit contributors",
		website = "https://oath-toolkit.codeberg.page/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "oathtool", "pskctool" },
		dev = {},
	},
	sub_provides = {
		main = { "liboath.so", "libpskc.so" },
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
			commands = { "oathtool" },
			libs = { "liboath.so.0", "libpskc.so.0" },
			hints = { dnf = "oathtool", pacman = "oath-toolkit", apt = "oathtool" },
		},
	},
	tags = { "c", "otp", "totp", "hotp", "pam", "library", "cli" },
	sources = {
		{
			url = "https://codeberg.org/oath-toolkit/oath-toolkit/releases/download/v"
				.. version
				.. "/oath-toolkit-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/pam",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/xmlsec",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/pam",
					"zoi:@core/xmlsec",
				},
			},
			dev = {
				required = {
					"zoi:@main/oath-toolkit",
				},
			},
		},
	},
})

local src = "oath-toolkit-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/liboath.so",
	"usr/lib/libpskc.so",
	"usr/lib/pkgconfig",
	"usr/share/gtk-doc",
	"usr/share/man/man3",
}

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-xmlsec-1.3.13.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run(
		[[
		rm -f "$ROOT"/usr/lib/*.la "$ROOT"/usr/lib/security/*.la
		install -Dm644 "$SRC/pam_oath/README" "$ROOT/usr/share/doc/oath-toolkit/PAM_README"
		install -Dm644 "$SRC/README" "$ROOT/usr/share/doc/oath-toolkit/README"
	]],
		{ SRC = src }
	)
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
		-- Upstream's tests (as Arch Linux's check(), which ignores their
		-- result), then the staged programs and libraries: RFC 4226's
		-- first HOTP value.
		main = [[
			make -C "$SRC" check || true
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test "$("$ROOT/usr/bin/oathtool" 3132333435363738393031323334353637383930)" = 755224
			"$ROOT/usr/bin/pskctool" --version | grep -qF "$VER"
			readelf -d "$ROOT/usr/lib/libpskc.so.0" | grep -q 'libxmlsec1'
			test -f "$ROOT/usr/lib/security/pam_oath.so"
			test -f "$ROOT/usr/share/man/man1/oathtool.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/liboath/oath.h"
			test -f "$ROOT/usr/include/pskc/pskc.h"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists libpskc liboath
			test -f "$ROOT/usr/share/gtk-doc/html/libpskc/index.html"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
