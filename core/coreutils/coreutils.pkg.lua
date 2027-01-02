local version = ZOI.VERSION or "9.13"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"e193619d9e58880ed7f5b1c5d4a0073aff0c910357653edfe94e84238ab4e6377ca5d3cd1fcab440c13fd68b061dee769c4557acab54be037026183e2288bb9d"
-- Release signing key (Pádraig Brady), matching Arch Linux's validpgpkeys.
local signing_key = "6C37DC12121A5006BC1DB804DF6FD971306037D9"

-- As Arch Linux builds it, from the release tarball (Arch builds the git
-- tag and adds the tarball's translations): OpenSSL for the digest
-- programs, and upstream's test suite. kill is left to util-linux and uptime
-- to procps-ng. Rocky Linux's patches are for 9.5 and Red Hat's additions
-- (i18n, df --direct, SELinux options); its security fixes are upstream.

metadata({
	name = "coreutils",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The basic file, shell and text manipulation utilities of the GNU operating system",
	website = "https://www.gnu.org/software/coreutils/",
	license = "GPL-3.0-or-later AND GFDL-1.3-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.gnu.org/software/coreutils/",
	},
	bins = {
		"b2sum",
		"base32",
		"base64",
		"basename",
		"basenc",
		"cat",
		"chgrp",
		"chmod",
		"chown",
		"chroot",
		"cksum",
		"comm",
		"cp",
		"csplit",
		"cut",
		"date",
		"dd",
		"df",
		"dir",
		"dircolors",
		"dirname",
		"du",
		"echo",
		"env",
		"expand",
		"expr",
		"factor",
		"false",
		"fmt",
		"fold",
		"groups",
		"head",
		"hostid",
		"id",
		"install",
		"join",
		"link",
		"ln",
		"logname",
		"ls",
		"md5sum",
		"mkdir",
		"mkfifo",
		"mknod",
		"mktemp",
		"mv",
		"nice",
		"nl",
		"nohup",
		"nproc",
		"numfmt",
		"od",
		"paste",
		"pathchk",
		"pinky",
		"pr",
		"printenv",
		"printf",
		"ptx",
		"pwd",
		"readlink",
		"realpath",
		"rm",
		"rmdir",
		"seq",
		"sha1sum",
		"sha224sum",
		"sha256sum",
		"sha384sum",
		"sha512sum",
		"shred",
		"shuf",
		"sleep",
		"sort",
		"split",
		"stat",
		"stdbuf",
		"stty",
		"sync",
		"tac",
		"tail",
		"tee",
		"test",
		"timeout",
		"touch",
		"tr",
		"true",
		"truncate",
		"tsort",
		"tty",
		"uname",
		"unexpand",
		"uniq",
		"unlink",
		"users",
		"vdir",
		"wc",
		"who",
		"whoami",
		"yes",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's coreutils stand in for these.
	compat = {
		commands = { "ls", "install", "mktemp", "sha512sum" },
		hints = { dnf = "coreutils", apt = "coreutils", pacman = "coreutils", zypper = "coreutils" },
	},
	tags = { "c", "cli", "coreutils" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/coreutils/coreutils-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/coreutils/coreutils-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/coreutils/coreutils-" .. version .. ".tar.xz",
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
					"zoi:@core/acl:dev",
					"zoi:@core/attr:dev",
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/gmp",
					"zoi:@core/libcap",
					"zoi:@core/libselinux",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/tar",
					"zoi:@core/texinfo",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/acl:libs",
			"zoi:@core/attr:libs",
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/libcap",
			"zoi:@core/libselinux",
			"zoi:@core/openssl",
		},
	},
})

local src = "coreutils-" .. version

function build()
	-- configure refuses to run as root without FORCE_UNSAFE_CONFIGURE
	-- (for builds as root in containers).
	sh.run(
		[[
		cd "$SRC"
		export FORCE_UNSAFE_CONFIGURE=1
		./configure --prefix=/usr --libexecdir=/usr/lib --with-openssl --with-selinux \
			--enable-no-install-program=kill,uptime
	]],
		{ SRC = src }
	)
	autotools.make(src)
end

function package()
	autotools.install(src)
	-- The info tools keep the directory file.
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it (the tests that need
	-- root skip themselves when run as a user). Arch ignores its result
	-- until glibc is fixed (https://debbugs.gnu.org/81875): gnulib's
	-- test-regex-el finds glibc 2.44's regex fastmap wrong for some bytes
	-- in the el_GR locale, a glibc bug and not coreutils'. gnulib's
	-- test-servent wants www to be an alias of http in /etc/services, where
	-- IANA's list (core/iana-etc) has two entries. These two are allowed to
	-- fail; any other failure fails the build. chgrp/from.sh expects group 1
	-- to have the name of user 1: it gets the group's own.
	sh.run(
		[[
		cd "$SRC"
		grep -qF '$(id -nu 1 || printf 1)' tests/chgrp/from.sh
		sed -i 's/$(id -nu 1 || printf 1)/$(getent group 1 | cut -d: -f1 | grep . || printf 1)/' tests/chgrp/from.sh
		grep -qF 'getent group 1' tests/chgrp/from.sh
	]],
		{ SRC = src }
	)
	sh.run([[make -C "$SRC" -k -j"$(nproc)" check || true]], { SRC = src })
	sh.run(
		[[
		cd "$SRC"
		test -f tests/test-suite.log && test -f gnulib-tests/test-suite.log
		status=0
		for t in $(find tests gnulib-tests -name '*.trs'); do
			case "$t" in
				gnulib-tests/test-regex-el.trs | gnulib-tests/test-servent.trs) continue ;;
			esac
			case "$(sed -n 's/^:test-result: //p' "$t")" in
				PASS | SKIP | XFAIL) ;;
				*)
					echo "test failed: ${t%.trs}" >&2
					cat "${t%.trs}.log" >&2
					status=1
					;;
			esac
		done
		exit "$status"
	]],
		{ SRC = src }
	)
	-- Then the staged programs.
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		b="$ROOT/usr/bin"
		"$b/ls" --version | grep -F "$VER"
		test "$(printf 'b\na\nc\n' | "$b/sort" | "$b/tr" -d '\n')" = abc
		test "$(printf 'zoi' | "$b/sha256sum" | "$b/cut" -d' ' -f1)" = "$(printf 'zoi' | sha256sum | cut -d' ' -f1)"
		test "$("$b/seq" 3 | "$b/paste" -sd+)" = "1+2+3"
		test ! -e "$b/kill"
		test ! -e "$b/uptime"
	]],
		{ VER = version }
	)
	return true
end
