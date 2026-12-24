local version = ZOI.VERSION or "1.8"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature, made with
-- the signing subkey (A3CC9C870B9D310ABAD4CF2F51722B08FE4745A2) of Simon
-- Josefsson's key, the one Arch Linux lists for his other releases
-- (oath-toolkit, libtasn1).
local sha512 =
	"8d1563608b725008abcf948146d1ffce2d9cceab8264196d349be7faded51c61bcaf45ddb92b5c7dca2948fca554856a20198bb2e3bda0f93c8259335e14c377"
local signing_keys = { "B1D2BD1375BECB784CF4F8C4D73CF638C53C06BE" }

-- Libntlm, a library for Microsoft's NTLM challenge-response
-- authentication (derived from Samba), built as Fedora builds it (Arch
-- Linux does not package it): the shared library, with upstream's checks.
-- It bundles gnulib, as upstream ships it.
--   main: the library
--   dev:  header, .so link and pkg-config file

metadata({
	name = "libntlm",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "NTLM authentication library",
	website = "https://gitlab.com/gsasl/libntlm",
	git = "https://gitlab.com/gsasl/libntlm",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon Josefsson, Grant Edwards and the Samba authors",
		website = "https://gitlab.com/gsasl/libntlm",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libntlm.so" },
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
			libs = { "libntlm.so.0" },
			hints = { dnf = "libntlm", apt = "libntlm0" },
		},
	},
	tags = { "c", "library", "authentication", "ntlm" },
	sources = {
		{
			url = "https://download.savannah.nongnu.org/releases/libntlm/libntlm-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/libntlm",
				},
			},
		},
	},
})

local src = "libntlm-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libntlm.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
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
		-- Upstream's checks (as Fedora's %check), then a program built
		-- against the staged library makes an NTLM negotiate message.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libntlm.so.0"
			# The headers and the .so link are in :dev: a whole copy to build with.
			all="$PWD/all"
			make -C "$SRC" DESTDIR="$all" install >/dev/null
			w="$(mktemp -d "$PWD/ntlm-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <ntlm.h>
#include <string.h>
int main(void)
{
	tSmbNtlmAuthRequest req;
	if (!ntlm_check_version(NTLM_VERSION))
		return 1;
	buildSmbNtlmAuthRequest(&req, "user", "DOMAIN");
	return memcmp(req.ident, "NTLMSSP", 8) == 0 ? 0 : 2;
}
EOF
			cc -I"$all/usr/include" "$w/t.c" -o "$w/t" -L"$all/usr/lib" -lntlm
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/ntlm.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libntlm)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
