local version = ZOI.VERSION or "2.6.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"870d0c34fbaa7520aad058ecd6509fe8eddd17430781a16d1e80484d4947307a7c641f0449183cbac1da611a85f82c9bee2d2d7bff76170fc2195b123100d22e"
-- Release signing key (Andreas Gruenbacher), as Rocky Linux keeps it, from
-- https://savannah.nongnu.org/people/viewgpg.php?user_id=15000 (also listed
-- by Arch Linux).
local signing_key = "259B3792B3D6D319212CC4DCD5BF9FEB0313653A"

-- As Rocky Linux's attr, libattr and libattr-devel:
--   main: attr, getfattr and setfattr (GPL-2.0-or-later)
--   libs: libattr.so.1 and /etc/xattr.conf, which says which attributes
--         copies keep (LGPL-2.1-or-later)
--   dev:  its headers (with Rocky's attr/xattr.h link to sys/xattr.h),
--         libattr.so and pkg-config file, and the library's manual pages
-- As Arch Linux and Rocky: xattr.conf without the NFSv4 ACL entries.

metadata({
	name = "attr",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Extended attribute utilities, library and headers",
	website = "https://savannah.nongnu.org/projects/attr",
	git = "https://git.savannah.nongnu.org/git/attr.git",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		-- The maintainer, who signs the releases; attr began at SGI.
		name = "Andreas Gruenbacher, SGI and the attr contributors",
		website = "https://savannah.nongnu.org/projects/attr",
	},
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "attr", "getfattr", "setfattr" },
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = {},
		libs = { "libattr.so" },
		dev = {},
	},
	sub_backup = {
		main = {},
		libs = { "${usrroot}/etc/xattr.conf" },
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
			commands = { "getfattr" },
			hints = { dnf = "attr", pacman = "attr", apt = "attr" },
		},
		libs = {
			libs = { "libattr.so.1" },
			hints = { dnf = "libattr", pacman = "attr", apt = "libattr1" },
		},
	},
	tags = { "c", "library", "cli", "filesystem" },
	sources = {
		{
			-- Rocky Linux's mirror first.
			url = {
				"https://download-mirror.savannah.gnu.org/releases/attr/attr-" .. version .. ".tar.xz",
				"https://download.savannah.nongnu.org/releases/attr/attr-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/make",
					-- the test suite
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/attr:libs",
					"zoi:@core/glibc",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
				},
			},
			-- attr/xattr.h links to glibc's sys/xattr.h.
			dev = {
				required = {
					"zoi:@core/attr:libs",
					"zoi:@core/glibc",
				},
			},
		},
	},
})

local src = "attr-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux and Rocky Linux: no NFSv4 ACL namespaces in
		-- xattr.conf (copying them breaks on other file systems).
		sh.run([[sed -i '/nfs/d' "$SRC/xattr.conf"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--libdir=/usr/lib",
			"--libexecdir=/usr/lib",
			"--sysconfdir=/etc",
			"--disable-static",
		})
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
	files.remove({ "usr/lib/libattr.la", "usr/share/doc/attr/COPYING*" })
	-- As Rocky Linux: attr/xattr.h for programs not yet using sys/xattr.h.
	sh.run([[ln -sf ../sys/xattr.h "$ROOT/usr/include/attr/xattr.h"]])
	if sub == "main" then
		files.remove({ "etc", "usr/include", "usr/lib", "usr/share/man/man3" })
	elseif sub == "libs" then
		files.keep({ "etc/xattr.conf", "usr/lib/libattr.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libattr.so", "usr/lib/pkgconfig", "usr/share/man/man3" })
	end

	zlicense(src .. "/doc/COPYING")
	zlicense(src .. "/doc/COPYING.LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite with the just-built library, as Rocky Linux
		-- runs it: only where the file system has extended attributes, and
		-- without the root getfattr test (it assumes no SELinux labels).
		sh.run(
			[[
			cd "$SRC"
			export LD_LIBRARY_PATH="$PWD/.libs${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
			if ! ./setfattr -n user.name -v value .; then
				echo "Extended attributes are not supported by this file system: the test suite does not run."
				exit 0
			fi
			sed -i 's|test/root/getfattr.test||' Makefile
			make -j"$(nproc)" check
		]],
			{ SRC = src }
		)
	elseif sub == "libs" then
		sh.run(
			[[
			test -L "$ROOT/usr/lib/libattr.so.1"
			test -s "$ROOT/etc/xattr.conf"
			if grep -q nfs "$ROOT/etc/xattr.conf"; then
				echo "xattr.conf still mentions nfs" >&2
				exit 1
			fi
		]]
		)
	elseif sub == "dev" then
		-- A program builds against the headers and links to the library.
		sh.run(
			[[
			test -L "$ROOT/usr/include/attr/xattr.h"
			test -f "$ROOT/usr/lib/pkgconfig/libattr.pc"
			cat > attr-test.c <<'C'
#include <stdio.h>
#include <attr/libattr.h>
#include <attr/error_context.h>
int main(void)
{
	/* 0 when the attribute is copied, as xattr.conf says. */
	printf("%d\n", attr_copy_check_permissions("user.test", NULL));
	return 0;
}
C
			gcc -I"$ROOT/usr/include" attr-test.c -o attr-test -L"$SRC/.libs" -lattr
			LD_LIBRARY_PATH="$SRC/.libs" ./attr-test
		]],
			{ SRC = src }
		)
	end
	return true
end
