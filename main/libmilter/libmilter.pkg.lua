local version = ZOI.VERSION or "8.18.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- sendmail's release tarball, which libmilter is part of; the hash matches
-- Arch Linux's PKGBUILD, Fedora's sources and Gentoo's Manifest (sha512).
-- Pinned by hash only: the signature (Sendmail Signing Key/2025,
-- 032312C7C0C2B1973D5013180C19D37CB7E6543E) is good, but made over SHA-1,
-- which Zoi does not accept.
local sha512 =
	"55515220ea84db4b56b8154efbf21aeb7161943c92bd63527cfc20169ea566e299cc289f0a6e160dc5637f656bdc451707003750d4b42a7894d40f35f51f6040"

-- libmilter, sendmail's library for mail filters (milters), which Postfix
-- and sendmail ask about every message; @main/clamav:milter is one. Built
-- as Arch Linux builds it, from sendmail's source and without sendmail: as
-- a shared library (sendmail itself only makes a static one), with a pool of
-- workers, poll(), IPv6 and Debian's socket activation, configured in
-- files/site.config.m4.
--   main: the library
--   dev:  headers and .so link

metadata({
	name = "libmilter",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Implementation of the sendmail mail filter (milter) API",
	website = "https://www.proofpoint.com/us/products/email-protection/open-source-email-solution",
	license = "Sendmail-8.23",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Proofpoint, Inc. and the sendmail contributors",
		website = "https://www.proofpoint.com/us/products/email-protection/open-source-email-solution",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libmilter.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			hints = { dnf = "sendmail-milter", pacman = "libmilter", apt = "libmilter1.0.1" },
		},
	},
	tags = { "c", "library", "mail", "filter" },
	sources = {
		{
			url = "https://ftp.sendmail.org/sendmail." .. version .. ".tar.gz",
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
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libmilter",
				},
			},
		},
	},
})

local src = "sendmail-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libmilter.so",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
			cp "$PKGLUADIR/files/site.config.m4" "$SRC/devtools/Site/"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[cd "$SRC/libmilter" && ./Build]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[
		install -d "$ROOT/usr/lib"
		cd "$SRC/libmilter"
		./Build DESTDIR="$ROOT" install
		rm -f "$ROOT"/usr/lib/*.a
	]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream has no tests: a program built against the staged library
		-- asks for its version and registers a filter.
		main = [[
			readelf -d "$ROOT/usr/lib/libmilter.so.1" | grep -qF '[libmilter.so.1]'
			w="$(mktemp -d "$PWD/milter-test.XXXXXX")"
			cat > "$w/t.c" <<'C'
#include <libmilter/mfapi.h>
int main(void)
{
	unsigned int major, minor, patch;
	struct smfiDesc filter = { .xxfi_name = "zoi", .xxfi_version = SMFI_VERSION };
	if (smfi_version(&major, &minor, &patch) != MI_SUCCESS || major != 1)
		return 1;
	return smfi_register(filter) == MI_SUCCESS ? 0 : 2;
}
C
			cc -I"$SRC/include" "$w/t.c" -o "$w/t" "$ROOT/usr/lib/libmilter.so.1"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libmilter/mfapi.h"
			test -f "$ROOT/usr/include/libmilter/mfdef.h"
			test -L "$ROOT/usr/lib/libmilter.so"
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
