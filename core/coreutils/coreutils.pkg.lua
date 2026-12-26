local version = ZOI.VERSION or "9.12"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"f25514cf02fd25365252d9a8f6fc5f8ed063fffdcb11c7eff380e3fa632741105d11b45ded332a2af5e913f77a143b68a2bd1fbdca0085e127fb17c80c35279b"
-- Upstream signs releases (key 6C37DC12121A5006BC1DB804DF6FD971306037D9,
-- Pádraig Brady), but when 9.12 was signed the key was only bound with a
-- SHA-1 self-signature, which Zoi's verifier rejects (its newer bindings
-- postdate the release). The signature was checked with gpg when this hash
-- was recorded; the pinned hash is the trust anchor.

-- As Arch Linux builds it, from the release tarball (Arch builds the git
-- tag and adds the tarball's translations): OpenSSL for the digest
-- programs, Arch's patch from upstream's list making env and printenv
-- quote only when writing to a terminal (patches/), and upstream's test
-- suite. kill is left to util-linux and uptime to procps-ng. Rocky Linux's patches are
-- for 9.5 and Red Hat's additions (i18n, df --direct, SELinux options);
-- its security fixes are upstream by 9.12.

metadata({
	name = "coreutils",
	repo = "core",
	version = version,
	revision = "10",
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
					"zoi:@core/patch",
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

function prepare()
	sh.run(
		[[cd "$SRC" && patch -Np1 -i "$PKGLUADIR/patches/0001-env-printenv-only-quote-when-outputting-to-terminals.patch"]],
		{ SRC = src }
	)
end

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
	-- in the el_GR locale, a glibc bug and not coreutils'. That test is
	-- allowed to fail; any other failure fails the build.
	sh.run([[make -C "$SRC" -k -j"$(nproc)" check || true]], { SRC = src })
	sh.run(
		[[
		cd "$SRC"
		test -f tests/test-suite.log && test -f gnulib-tests/test-suite.log
		status=0
		for t in $(find tests gnulib-tests -name '*.trs'); do
			case "$(sed -n 's/^:test-result: //p' "$t")" in
				PASS | SKIP | XFAIL) ;;
				*)
					if [ "$t" != gnulib-tests/test-regex-el.trs ]; then
						echo "test failed: ${t%.trs}" >&2
						cat "${t%.trs}.log" >&2
						status=1
					fi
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
