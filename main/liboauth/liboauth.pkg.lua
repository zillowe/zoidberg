local version = ZOI.VERSION or "1.0.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.0.3 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Upstream does not sign it.
local sha512 =
	"94976f9e1ae451b3b312664b8d3e7858913673ef783539df4a033a55ffa05e56410a3dab0cfd8a1d9e839bd6d7fedd3258ac8819c7d3cf1357a862174bf49a71"

-- OAuth 1.0 (RFC 5849) request signing in C, built with autotools as Arch
-- Linux's liboauth: NSS for the hashes and signatures, libcurl for HTTP,
-- linked with --as-needed as Arch; upstream's tests run in test() as Arch
-- runs them.
-- Difference from Arch Linux: Arch builds a later commit of the master
-- branch (1.0.3+r16, build system fixes only); this is the 1.0.3 release,
-- whose archive is published with a hash (Alpine Linux builds it too).
-- Split into main (the library and manual page) and dev (header, .so link
-- and pkg-config file).

metadata({
	name = "liboauth",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library implementing OAuth Core RFC 5849",
	website = "https://github.com/x42/liboauth",
	git = "https://github.com/x42/liboauth",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Robin Gareus",
		website = "https://github.com/x42/liboauth",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "liboauth.so" },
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
			libs = { "liboauth.so.0" },
			hints = { dnf = "liboauth", pacman = "liboauth", apt = "liboauth0" },
		},
	},
	tags = { "c", "library", "oauth", "web" },
	sources = {
		{
			url = "https://github.com/x42/liboauth/archive/v" .. version .. ".tar.gz",
			name = "liboauth-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/nss",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/glibc",
					"zoi:@core/nss",
				},
			},
			dev = {
				required = {
					"zoi:@main/liboauth",
				},
			},
		},
	},
})

local src = "liboauth-" .. version
local dev_files = { "usr/include", "usr/lib/liboauth.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--enable-nss",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.MIT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (signatures against the RFC's examples), as Arch
		-- Linux runs them, then the staged library links NSS.
		main = [[
			# The build system has no en_US.UTF-8 locale.
			sed -i 's/"en_US\.UTF-8"/"C.UTF-8"/' "$SRC/tests/commontest.c"
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/liboauth.so.0"
			readelf -d "$ROOT/usr/lib/liboauth.so.0" | grep -q 'libnss3'
		]],
		dev = [[
			test -f "$ROOT/usr/include/oauth.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion oauth)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
