local version = ZOI.VERSION or "0.10.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the signed git tag (Stefan Berger,
-- B818B9CADF9089C2D5CEC66B75AD65802A0B4211), which needs a checkout.
local sha512 =
	"e7815f50a3912bb833e01a2051e1b8a84ab666401a389cf47c5539751bd28d97ef0405b8780103c176329c9ec08663d4802303e32444802b9af0d708f8a3b540"

-- The software TPM 1.2 and TPM 2.0 library swtpm is built on, as Arch Linux
-- builds it (OpenSSL crypto, TPM 2.0), split into main and dev. Arch's GCC 15
-- fix (a405c830) is part of 0.10.3.

metadata({
	name = "libtpms",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Software emulation of a Trusted Platform Module (TPM 1.2 and TPM 2.0)",
	website = "https://github.com/stefanberger/libtpms",
	git = "https://github.com/stefanberger/libtpms",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stefan Berger, IBM and the libtpms contributors",
		website = "https://github.com/stefanberger/libtpms",
	},
	-- main: libtpms.so.0
	-- dev: its headers, libtpms.so, pkg-config file and manual pages
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libtpms.so" },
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
			libs = { "libtpms.so.0" },
			hints = { dnf = "libtpms", pacman = "libtpms", apt = "libtpms0" },
		},
	},
	tags = { "c", "library", "tpm", "security", "emulator" },
	sources = {
		{
			url = "https://github.com/stefanberger/libtpms/archive/v" .. version .. ".tar.gz",
			name = "libtpms-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/perl", -- pod2man, for the manual pages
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
					"zoi:@core/openssl",
				},
			},
			dev = {
				required = {
					"zoi:@core/libtpms",
				},
			},
		},
	},
})

local src = "libtpms-" .. version

function prepare()
	-- The tag's archive has no generated build files (Arch Linux runs
	-- autoreconf too).
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf --install --force]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- As Arch Linux.
		autotools.configure(src, {
			"--with-openssl",
			"--with-tpm2",
			"--disable-static",
		})
		autotools.as_needed(src)
		sh.run([[PATH="$PATH:/usr/bin/core_perl" make -C "$SRC" -j"$(nproc)"]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/libtpms.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libtpms.so.*" })
	elseif sub == "dev" then
		files.remove({ "usr/lib/libtpms.so.*" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite (TPM 1.2 and 2.0 commands against the
		-- built library), as Arch Linux runs it.
		autotools.check(src)
		sh.run([[test -e "$ROOT/usr/lib/libtpms.so.0"]])
	elseif sub == "dev" then
		sh.run(
			[[
			test -f "$ROOT/usr/include/libtpms/tpm_library.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libtpms
			cat > libtpms-test.c <<'C'
#include <stdio.h>
#include <libtpms/tpm_library.h>
int main(void)
{
	/* The library's version, as the header and the library agree. */
	return TPMLIB_GetVersion() == TPM_LIBRARY_VERSION ? 0 : 1;
}
C
			gcc -I"$ROOT/usr/include" libtpms-test.c -o libtpms-test -L"$SRC/src/.libs" -ltpms
			LD_LIBRARY_PATH="$SRC/src/.libs" ./libtpms-test
		]],
			{ SRC = src }
		)
	end
	return true
end
