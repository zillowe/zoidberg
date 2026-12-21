local version = ZOI.VERSION or "5.3.20"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local basever = string.match(version, "^(%d+%.%d+)")
local patchlevel = string.match(version, "^%d+%.%d+%.(%d+)$") or "0"
-- The hash matches Gentoo's Manifest; the patches (patches/, upstream's
-- official bash53-NNN) match Arch Linux's b2sums.
local sha512 =
	"426702c8b0fb9e0c9956259973ce5b657890fd47f4f807a64febf20077bb48d0b91474ed6e843d2ef277186b46c5fffa79b808da9b48d4ec027d5e2de1b28ed8"
-- Upstream signs releases and patches (key 7C0135FB088AAF6C66C650B9BB5869F064EA74AB,
-- Chet Ramey), but the key is only bound with SHA-1 self-signatures, which
-- Zoi's verifier rejects. The signatures were checked with gpg when this hash
-- and the patches were recorded; the pinned hash is the trust anchor.

-- As Arch Linux builds it: upstream's patches, its paths and startup files
-- (files/, Arch's, with Zoi's command-not-found handler in bash.bashrc) and
-- its test suite. Split as Rocky Linux's bash and bash-devel:
--   main: bash, sh and rbash, the loadable builtins (/usr/lib/bash, as Arch
--         ships them), startup files and documentation
--   dev:  the headers, bash.pc and upstream's loadables.h and sample
--         Makefiles, for building loadable builtins
-- As Rocky Linux, `man sh` shows bash's manual page. Rocky Linux's own
-- patches are for 5.2 and Red Hat's additions (audit and syslog logging of
-- commands, /usr/bin wrappers of builtins); they are not taken.

metadata({
	name = "bash",
	repo = "core",
	version = version,
	revision = "7",
	debug = { sub_package = true },
	description = "The GNU Bourne Again shell",
	website = "https://www.gnu.org/software/bash/bash.html",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "bash", "sh", "rbash", "bashbug" },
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
			commands = { "bash" },
			hints = { dnf = "bash", pacman = "bash", apt = "bash" },
		},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/bash.bashrc",
			"${usrroot}/etc/bash.bash_logout",
			"${usrroot}/etc/skel/.bashrc",
			"${usrroot}/etc/skel/.bash_profile",
			"${usrroot}/etc/skel/.bash_logout",
		},
		dev = {},
	},
	tags = { "c", "shell", "bash" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/bash/bash-" .. basever .. ".tar.gz",
				"https://ftp.gnu.org/gnu/bash/bash-" .. basever .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/bash/bash-" .. basever .. ".tar.gz",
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
					"zoi:@core/bison",
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/readline",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/ncurses",
					"zoi:@core/readline",
				},
			},
			dev = {
				required = {
					"zoi:@core/bash:main",
				},
			},
		},
	},
})

hooks({
	post_install = {
		"[ -f /etc/shells ] && grep -qe '^/bin/bash$' /etc/shells || echo '/bin/bash' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/bash$' /etc/shells || echo '/usr/bin/bash' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/bin/sh$' /etc/shells || echo '/bin/sh' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/sh$' /etc/shells || echo '/usr/bin/sh' >> /etc/shells",
	},
	post_upgrade = {
		"[ -f /etc/shells ] && grep -qe '^/bin/bash$' /etc/shells || echo '/bin/bash' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/bash$' /etc/shells || echo '/usr/bin/bash' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/bin/sh$' /etc/shells || echo '/bin/sh' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/sh$' /etc/shells || echo '/usr/bin/sh' >> /etc/shells",
	},
})

local src = "bash-" .. basever

function prepare()
	once.run("prepared", function()
		-- Upstream's official patches, up to the patch level of the version.
		-- They change parse.y together with the parser bison made from it
		-- (y.tab.c), and configure.ac with configure: the generated files
		-- are made newer, so make uses them as patched instead of running
		-- bison and autoconf again.
		sh.run(
			[[
			cd "$SRC"
			flat=$(echo "$BASEVER" | tr -d '.')
			p=1
			while [ "$p" -le "$PLEVEL" ]; do
				patch -Np0 -i "$PKGLUADIR/patches/bash$flat-$(printf '%03d' "$p")"
				p=$((p + 1))
			done
			touch -c aclocal.m4 configure Makefile.in y.tab.c y.tab.h
		]],
			{ SRC = src, BASEVER = basever, PLEVEL = patchlevel }
		)
	end)
end

function build()
	once.run("built", function()
		-- Arch Linux's paths: PATH for shells started without one, the
		-- utilities `command -p` finds, the system-wide startup files in
		-- /etc, and ~/.bash_profile read by login shells that are not
		-- interactive (as `bash -l -c`). gnu17 as Arch: bash 5.3 does not
		-- build as C23, GCC 15's default. They are added to the build
		-- flags, which default to the optimised, hardened flags Arch
		-- Linux's makepkg uses (an empty CFLAGS would build without
		-- optimisation).
		sh.run(
			[[
			cd "$SRC"
			export CFLAGS="${CFLAGS:--g -O2 -pipe -fno-plt -fexceptions -Wp,-D_FORTIFY_SOURCE=3 -Wformat -Werror=format-security -fstack-clash-protection -fcf-protection} \
				-DDEFAULT_PATH_VALUE='\"/usr/local/sbin:/usr/local/bin:/usr/bin\"' \
				-DSTANDARD_UTILS_PATH='\"/usr/bin\"' \
				-DSYS_BASHRC='\"/etc/bash.bashrc\"' \
				-DSYS_BASH_LOGOUT='\"/etc/bash.bash_logout\"' \
				-DNON_INTERACTIVE_LOGIN_SHELLS \
				-std=gnu17"
			export LDFLAGS="${LDFLAGS:--Wl,-O1 -Wl,--sort-common -Wl,--as-needed -Wl,-z,relro -Wl,-z,now}"
			./configure --prefix=/usr \
				--with-curses \
				--enable-readline \
				--without-bash-malloc \
				--with-installed-readline
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files, as Rocky
	-- Linux's %files lists them.
	autotools.install(src)
	sh.run([[
		ln -sf bash "$ROOT/usr/bin/sh"
		ln -sf bash "$ROOT/usr/bin/rbash"
		ln -sf bash.1 "$ROOT/usr/share/man/man1/sh.1"
		rm -f "$ROOT/usr/share/info/dir"

		# System-wide startup files, and the skeletons of users' own.
		install -Dm644 "$PKGLUADIR/files/system.bashrc" "$ROOT/etc/bash.bashrc"
		install -Dm644 "$PKGLUADIR/files/system.bash_logout" "$ROOT/etc/bash.bash_logout"
		install -dm755 "$ROOT/etc/skel"
		install -m644 "$PKGLUADIR/files/dot.bashrc" "$ROOT/etc/skel/.bashrc"
		install -m644 "$PKGLUADIR/files/dot.bash_profile" "$ROOT/etc/skel/.bash_profile"
		install -m644 "$PKGLUADIR/files/dot.bash_logout" "$ROOT/etc/skel/.bash_logout"
	]])
	if sub == "main" then
		files.remove({
			"usr/include",
			"usr/lib/pkgconfig",
			"usr/lib/bash/Makefile.*",
			"usr/lib/bash/loadables.h",
		})
	elseif sub == "dev" then
		files.keep({
			"usr/include/bash",
			"usr/lib/pkgconfig/bash.pc",
			"usr/lib/bash/Makefile.*",
			"usr/lib/bash/loadables.h",
		})
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite, as Arch Linux runs it (it reports
		-- differences in its output, some of them expected where locales
		-- are missing, without failing). Then the staged shell: its
		-- version, the paths built in, and a loadable builtin.
		-- Its output goes to a file: parts of it are not UTF-8, which Zoi
		-- does not accept from a command.
		sh.run(
			[[
			make -C "$SRC" check > check.log 2>&1 || {
				tail -n 100 check.log | LC_ALL=C tr -cd '\11\12\40-\176'
				exit 1
			}
		]],
			{ SRC = src }
		)
		sh.run(
			[[
			b="$ROOT/usr/bin/bash"
			"$b" --version | grep -F "version $VER"
			test "$(readlink "$ROOT/usr/bin/sh")" = bash
			test "$(env -i "$b" --norc --noprofile -c 'echo "$PATH"')" = /usr/local/sbin:/usr/local/bin:/usr/bin
			strings "$b" | grep -qx /etc/bash.bashrc
			test "$("$b" -c 'x=(a b c); echo "${#x[@]} ${x[2]^^}"')" = "3 C"
			test "$("$b" -c "enable -f '$ROOT/usr/lib/bash/basename' basename && basename /a/b/c.txt .txt")" = c
			test -s "$ROOT/etc/skel/.bashrc"
		]],
			{ VER = version }
		)
	elseif sub == "dev" then
		-- A loadable builtin builds against the staged headers and runs in
		-- the just-built shell.
		sh.run(
			[[
			test -f "$ROOT/usr/lib/pkgconfig/bash.pc"
			test -f "$ROOT/usr/lib/bash/loadables.h"
			inc="$ROOT/usr/include/bash"
			cat > zoitest.c <<'C'
#include <config.h>
#include <stdio.h>
#include "builtins.h"
#include "shell.h"
#include "common.h"

static int zoitest_builtin(WORD_LIST *list)
{
	puts("zoi loadable builtin");
	return EXECUTION_SUCCESS;
}

static char *zoitest_doc[] = { "Prints a line.", NULL };

struct builtin zoitest_struct = {
	"zoitest", zoitest_builtin, BUILTIN_ENABLED, zoitest_doc, "zoitest", 0
};
C
			gcc -fPIC -shared -DHAVE_CONFIG_H -DSHELL -DLOADABLE_BUILTIN -I"$inc" -I"$inc/include" -I"$inc/builtins" \
				zoitest.c -o zoitest.so
			test "$("$SRC/bash" -c "enable -f $PWD/zoitest.so zoitest && zoitest")" = "zoi loadable builtin"
		]],
			{ SRC = src }
		)
	end
	return true
end
