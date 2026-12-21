local version = ZOI.VERSION or "2.4.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"d81737abe566310a1a9de207cbf204449bd55ce5b549c6613e5f474a6592e03fac7c80826ddce7543a954d32b99d8b5e25c5e3dcc5fab7b1b381627cc1240de6"
-- Release signing key (Andreas Gruenbacher), as Rocky Linux keeps it, from
-- https://savannah.nongnu.org/people/viewgpg.php?user_id=15000. It expired
-- in 2018 (Zoi only warns about that); the signature still has to verify
-- with it. Releases may also come signed by Mike Frysinger (user_id=42032),
-- whose key Rocky Linux lists for that.
local signing_key = "259B3792B3D6D319212CC4DCD5BF9FEB0313653A"

-- As Rocky Linux's acl, libacl and libacl-devel:
--   main: getfacl, setfacl and chacl (GPL-2.0-or-later)
--   libs: libacl.so.1, which most programs that handle ACLs load
--         (LGPL-2.1-or-later)
--   dev:  its headers, libacl.so and pkg-config file, and the library's
--         manual pages and documentation (LGPL-2.1-or-later)

metadata({
	name = "acl",
	repo = "core",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "Access control list utilities, library and headers",
	website = "https://savannah.nongnu.org/projects/acl",
	git = "https://git.savannah.nongnu.org/git/acl.git",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		-- The maintainer, who signs the releases; acl began at SGI.
		name = "Andreas Gruenbacher, SGI and the acl contributors",
		website = "https://savannah.nongnu.org/projects/acl",
	},
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "chacl", "getfacl", "setfacl" },
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = { "libacl.so" },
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
			commands = { "getfacl" },
			hints = { dnf = "acl", pacman = "acl", apt = "acl" },
		},
		libs = {
			libs = { "libacl.so.1" },
			hints = { dnf = "libacl", pacman = "acl", apt = "libacl1" },
		},
	},
	tags = { "c", "library", "cli", "filesystem", "acl" },
	sources = {
		{
			-- Rocky Linux's mirror first.
			url = {
				"https://download-mirror.savannah.gnu.org/releases/acl/acl-" .. version .. ".tar.xz",
				"https://download.savannah.nongnu.org/releases/acl/acl-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- attr/error_context.h, which libacl includes; nothing
					-- links to libattr.
					"zoi:@core/attr:dev",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/acl:libs",
					"zoi:@core/glibc",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
				},
			},
			-- The headers include nothing outside acl and glibc.
			dev = {
				required = {
					"zoi:@core/acl:libs",
				},
			},
		},
	},
})

local src = "acl-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--libdir=/usr/lib", "--libexecdir=/usr/lib", "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files, as Rocky
	-- Linux's %files lists them. No libtool archive, and the licenses only
	-- under /usr/share/licenses (zlicense below).
	autotools.install(src)
	files.remove({ "usr/lib/libacl.la", "usr/share/doc/acl/COPYING*" })
	if sub == "main" then
		files.remove({
			"usr/include",
			"usr/lib",
			"usr/share/man/man3",
			"usr/share/doc/acl/libacl.txt",
			"usr/share/doc/acl/extensions.txt",
		})
	elseif sub == "libs" then
		files.keep({ "usr/lib/libacl.so.*" })
	elseif sub == "dev" then
		files.remove({
			"usr/bin",
			"usr/share/locale",
			"usr/share/man/man1",
			"usr/share/man/man5",
			"usr/lib/libacl.so.*",
			"usr/share/doc/acl/CHANGES",
		})
	end

	zlicense(src .. "/doc/COPYING")
	zlicense(src .. "/doc/COPYING.LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite, with the just-built library, as Rocky Linux
		-- runs it. It needs a file system with ACLs. As root, the tests that
		-- need the daemon user in the bin group, and the bin user able to
		-- reach the build directory, are left out when that does not hold
		-- (Rocky Linux's checks, with 2.4's .run test names).
		sh.run(
			[[
			cd "$SRC"
			export LD_LIBRARY_PATH="$PWD/.libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
			if ! ./setfacl -m "u:$(id -u):rwx" .; then
				echo "ACLs are not supported by this file system: the test suite does not run."
				exit 0
			fi
			if [ "$(id -u)" = 0 ]; then
				if ! id -nG daemon 2>/dev/null | grep -qw bin; then
					sed -i 's|test/root/permissions.run||' Makefile
				fi
				if ! command -v runuser >/dev/null || ! runuser -u bin -- "$PWD/setfacl" --version; then
					sed -i 's|test/root/setfacl.run||' Makefile
				fi
			fi
			make -j"$(nproc)" check
		]],
			{ SRC = src }
		)
	elseif sub == "libs" then
		sh.run(
			[[
			test -L "$ROOT/usr/lib/libacl.so.1"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$SRC/.libs/getfacl" --version
		]],
			{ SRC = src }
		)
	elseif sub == "dev" then
		sh.run(
			[[
			test -f "$ROOT/usr/include/sys/acl.h"
			test -f "$ROOT/usr/lib/pkgconfig/libacl.pc"
			cat > acl-test.c <<'C'
#include <stdio.h>
#include <acl/libacl.h>
int main(void)
{
	acl_t acl = acl_from_mode(0644);

	if (!acl || acl_valid(acl))
		return 1;
	acl_free(acl);
	puts("ok");
	return 0;
}
C
			gcc -I"$ROOT/usr/include" acl-test.c -o acl-test -L"$SRC/.libs" -lacl
			LD_LIBRARY_PATH="$SRC/.libs" ./acl-test
		]],
			{ SRC = src }
		)
	end
	return true
end
