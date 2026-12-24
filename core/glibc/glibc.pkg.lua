local version = ZOI.VERSION or "2.44"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"963dc0275f7738653379909b64ee32e28f13cca77440f2cf9bd0ab82cb183f6cd1f7376d25cc5442de69b972713bd81bf0e38dbcca9b2a4d6649843e76fd50a5"
-- Release signing key (Andreas K. Huettel, glibc release manager), from
-- upstream's published location https://www.akhuettel.de/key-atwork.txt (the
-- key Gentoo's sec-keys/openpgp-keys-glibc verifies releases with).
local signing_key = "35B17DF5752577CA0C541CEB94BFDF4484AD142F"

-- As Arch Linux builds it (glibc and glibc-locales; no lib32-glibc), from
-- the 2.44 release plus the release/2.44/master branch (patches/0001; Arch
-- builds the same branch from git, 12 commits behind). Rocky Linux ships
-- 2.39 with Red Hat's backports; every CVE fix it carries for 2026 is in
-- 2.44 or in patches/0001, and its build options (bind-now, stack
-- protector, fortify source, CET) are Arch's too.

metadata({
	name = "glibc",
	repo = "core",
	version = version,
	revision = "5",
	-- The dynamic loader, libc and libthread_db keep their symbols and debug
	-- info: valgrind needs the loader's symbols and gdb needs libthread_db's
	-- to debug threads.
	debug = {
		sub_package = true,
		exclude = {
			"usr/lib/ld-linux*.so*",
			"usr/lib/libc.so*",
			"usr/lib/libthread_db.so*",
		},
	},
	description = "GNU C Library for Parlex Linux",
	website = "https://www.gnu.org/software/libc",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = {
		"gencat",
		"getconf",
		"getent",
		"iconv",
		"ldconfig",
		"locale-gen",
		"localedef",
		"makedb",
		"sprof",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		locales = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		-- glibc plus the locales: long on the default 2-vCPU runner.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	types = { "source" },
	zoios = true,
	-- On other systems the host's GNU C library stands in for this one.
	compat = {
		libs = { "libc.so.6", "libm.so.6", "libpthread.so.0", "libdl.so.2", "ld-linux-x86-64.so.2" },
		hints = { dnf = "glibc", apt = "libc6", pacman = "glibc", zypper = "glibc" },
	},
	zsa = false,
	-- As Arch Linux: _FORTIFY_SOURCE breaks building glibc's own test
	-- suite and is not needed for the libraries (--enable-fortify-source
	-- builds the fortified functions).
	build_flags = {
		-- Nor link-time optimisation, as Arch Linux (options=(!lto)).
		cflags = { remove = { "-Wp,-D_FORTIFY_SOURCE=3", "-flto=auto", "-ffat-lto-objects" } },
		ldflags = { remove = { "-flto=auto" } },
	},
	-- Parlex builds no 32-bit (multilib) glibc (Arch Linux's lib32-glibc).
	sub_packages = { "main", "locales" },
	main_subs = { "main" },
	backup = {
		"${usrroot}/etc/gai.conf",
		"${usrroot}/etc/locale.gen",
		"${usrroot}/etc/tunables.conf",
		"${usrroot}/etc/tunables.conf.d/shstk.conf",
	},
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/glibc/glibc-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/glibc/glibc-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/glibc/glibc-" .. version .. ".tar.xz",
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
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/bison",
					"zoi:@core/gawk",
					"zoi:@core/sed",
					"zoi:@core/texinfo",
					"zoi:@core/gettext",
					"zoi:@core/diffutils",
					"zoi:@core/perl",
					-- hardlink, for the locales
					"zoi:@core/util-linux",
				},
			},
		},
	},
	runtime = {
		-- As Arch Linux: the kernel headers glibc's own headers include, so
		-- C programs build on the installed system. Arch Linux's tzdata is
		-- left out: core/tzdata depends on glibc, and Zoi refuses
		-- dependency cycles (the base package installs tzdata).
		required = {
			"zoi:@core/filesystem",
			"zoi:@core/iana-etc",
			"zoi:@core/linux/api-headers",
		},
		sub_packages = {
			locales = {
				required = {
					"zoi:@core/glibc",
				},
			},
		},
	},
})

local src = "glibc-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# Fixes from the release/2.44/master branch made after the
			# release.
			patch -Np1 -i "$PKGLUADIR/patches/0001-backports-from-release-2.44-master.patch"
			# The patch updates these configure scripts together with their
			# configure.ac; keep the scripts newer so make never reruns
			# autoconf.
			touch sysdeps/ieee754/ldbl-opt/configure \
				sysdeps/unix/sysv/linux/powerpc/configure
			cd ..
			mkdir -p glibc-build locales
		]],
			{ SRC = src }
		)
	end)
end

-- A job's log on GitLab ends after 4 MiB, which glibc's compiler commands
-- fill long before the tests: `quietly LOG COMMAND...` writes them to a file
-- and shows its end only when the command fails.
local quietly = [[
		quietly() {
			log="$1"; shift
			"$@" > "$log" 2>&1 || { tail -n 200 "$log" >&2; return 1; }
		}
]]

function build()
	-- Arch Linux's options. memusagestat is not built (--without-gd):
	-- Zoidberg has no gd. -Wp,-D_FORTIFY_SOURCE=3 is taken out of CFLAGS by
	-- build_flags, as Arch Linux does in build().
	once.run("built", function()
		sh.run(
			quietly .. [[
			cd glibc-build
			cat > configparms <<'EOF'
slibdir=/usr/lib
rtlddir=/usr/lib
sbindir=/usr/bin
rootsbindir=/usr/bin
EOF
			"../$SRC/configure" \
				--prefix=/usr \
				--libdir=/usr/lib \
				--libexecdir=/usr/lib \
				--with-headers=/usr/include \
				--with-bugurl=https://gitlab.com/zillowe/zillwen/zusty/zoidberg/-/work_items \
				--enable-bind-now \
				--enable-cet \
				--enable-fortify-source \
				--enable-kernel=4.4 \
				--enable-multi-arch \
				--enable-sframe \
				--enable-stack-protector=strong \
				--enable-systemtap \
				--disable-nscd \
				--disable-profile \
				--disable-werror \
				--without-gd
			quietly ../build.log make -O -j"$(nproc)"
			# The Info manual, built here for reproducibility (as Arch Linux).
			quietly ../info.log make info
			cd ..

			# Every supported locale, compiled here rather than at install
			# time, for the locales sub-package (and C.UTF-8 for glibc).
			quietly locales.log make -C "$SRC/localedata" objdir="$PWD/glibc-build" \
				DESTDIR="$PWD/locales" install-locale-files
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "locales" then
		sh.run([[
			mkdir -p "$ROOT"
			cp -a locales/. "$ROOT/"
			rm -r "$ROOT/usr/lib/locale/C.utf8"
			# The locales share most of their files: hard links, as Arch
			# Linux.
			hardlink -c "$ROOT/usr/lib/locale"
		]])
	else
		sh.run(
			quietly .. [[
			quietly install.log make -C glibc-build DESTDIR="$ROOT" install
			# The Info index is generated on the target, never shipped; the
			# loader cache is made there by the ldconfig hook.
			rm -f "$ROOT/usr/share/info/dir" "$ROOT/etc/ld.so.cache"
			# Shipped by tzdata.
			rm -f "$ROOT"/usr/bin/{tzselect,zdump,zic}

			cd "$SRC"
			install -dm755 "$ROOT/usr/lib/locale" "$ROOT/etc/locale.gen.d"
			install -m644 posix/gai.conf "$ROOT/etc/gai.conf"

			# locale-gen and /etc/locale.gen (Arch Linux's), listing every
			# supported locale, commented out; drop-ins go in
			# /etc/locale.gen.d.
			install -m755 "$PKGLUADIR/files/locale-gen" "$ROOT/usr/bin/locale-gen"
			install -m644 "$PKGLUADIR/files/locale.gen.txt" "$ROOT/etc/locale.gen"
			sed -e '1,3d' -e 's|/| |g' -e 's|\\| |g' -e 's|^|#|g' \
				localedata/SUPPORTED >> "$ROOT/etc/locale.gen"
			sed -e '1,3d' -e 's|/| |g' -e 's| \\||g' \
				localedata/SUPPORTED > "$ROOT/usr/share/i18n/SUPPORTED"

			# C.UTF-8 is always available, as Arch Linux.
			cp -r ../locales/usr/lib/locale/C.utf8 -t "$ROOT/usr/lib/locale"
			sed -i '/#C\.UTF-8 /d' "$ROOT/etc/locale.gen"

			# SystemTap tracing probes (libstdc++ uses them for exceptions,
			# which gdb's catch command reads).
			install -Dm644 "$PKGLUADIR/files/sdt.h" "$ROOT/usr/include/sys/sdt.h"
			install -Dm644 "$PKGLUADIR/files/sdt-config.h" "$ROOT/usr/include/sys/sdt-config.h"

			# Tunables.
			install -Dm644 "$PKGLUADIR/files/tunables.conf" -t "$ROOT/etc/"
			install -Dm644 "$PKGLUADIR/files/shstk.conf" -t "$ROOT/etc/tunables.conf.d/"

			# No lib64/ here: @core/filesystem makes /lib64 a symlink to
			# usr/lib, so /lib64/ld-linux-x86-64.so.2 already resolves to
			# the real loader. Shipping lib64/ld-linux-x86-64.so.2 ->
			# ../usr/lib/... wrote that symlink through /lib64 onto the
			# loader itself, breaking every program in the system.
			# (/etc/nsswitch.conf is @core/filesystem's, as Arch Linux.)
		]],
			{ SRC = src }
		)

		-- Arch Linux's pacman hooks: locale-gen when glibc or the locale
		-- configuration changes, the loader and iconv caches, and their
		-- removal with glibc.
		for _, hook in ipairs({
			"locale-gen",
			"remove-locale-archive",
			"ldconfig",
			"remove-ldconfig-cache",
			"iconvconfig",
			"remove-iconvconfig-cache",
		}) do
			zcp("${pkgluadir}/hooks/" .. hook .. ".hook.yaml", "${pkgstore}/hooks/glibc-" .. hook .. ".hook.yaml")
		end
	end

	-- Every sub-package gets its own copy (sub-packages never share files).
	-- LICENSES holds the notices for the parts under other licenses.
	zlicense(src .. "/COPYINGv2")
	zlicense(src .. "/COPYINGv3")
	zlicense(src .. "/COPYING.LIB")
	zlicense(src .. "/COPYING.LESSERv2")
	zlicense(src .. "/LICENSES")
end

-- Tests Arch Linux skips: they need system calls its build container
-- filters (clock, memlock, pkey) or a debugger attaching to a process, and
-- the same holds in Zoi's build sandbox. Removed from upstream's lists, by
-- test name and the Makefile that lists it, as Arch Linux does.
local skipped_tests = {
	{ "tst-ldconfig-cache", "elf/Makefile" },
	{ "tst-pthread-gdb-attach", "nptl/Makefile" },
	{ "tst-pthread-gdb-attach-static", "nptl/Makefile" },
	{ "test-errno-linux", "sysdeps/unix/sysv/linux/Makefile" },
	{ "tst-mlock2", "sysdeps/unix/sysv/linux/Makefile" },
	{ "tst-ntp_gettime", "sysdeps/unix/sysv/linux/Makefile" },
	{ "tst-ntp_gettimex", "sysdeps/unix/sysv/linux/Makefile" },
	{ "tst-pkey", "sysdeps/unix/sysv/linux/Makefile" },
	{ "tst-mseal-pkey", "sysdeps/unix/sysv/linux/Makefile" },
	{ "tst-process_mrelease", "sysdeps/unix/sysv/linux/Makefile" },
	{ "tst-shstk-legacy-1g", "sysdeps/x86_64/Makefile" },
	{ "tst-adjtime", "time/Makefile" },
}

-- Tests that are run but may fail, each with the reason, written to
-- upstream's allowed-failures.txt (make check fails on any other failure,
-- as it does for Arch Linux). Add a test here only with the reason it
-- fails on the build machine rather than in glibc.
local known_test_failures = {
	-- Compares glibc's pidfd constants with the kernel headers', and fails
	-- when the headers (core/linux/api-headers, newer than glibc 2.44)
	-- define new ones. Rocky Linux allows it for the same reason.
	{ "misc/tst-pidfd-consts", "kernel headers newer than glibc" },
	-- The loader fails as they expect (status 127, "cannot open shared
	-- object file"), but the message also ends in "No such file or
	-- directory" in the build environment, and they compare all of it.
	{ "elf/tst-rtld-dash-dash", "error message ends in the reason" },
	{ "elf/tst-rtld-does-not-exist", "error message ends in the reason" },
	-- Looks for a user other than root in /etc/passwd, and the build
	-- environment has only root.
	{ "nss/tst-nss-test_errno", "no user but root" },
}

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "locales" then
		-- Every supported locale is there, compiled.
		sh.run([[
			test -f "$ROOT/usr/lib/locale/de_DE.utf8/LC_CTYPE"
			test -f "$ROOT/usr/lib/locale/ja_JP.utf8/LC_COLLATE"
			test ! -e "$ROOT/usr/lib/locale/C.utf8"
			test "$(find "$ROOT/usr/lib/locale" -mindepth 1 -maxdepth 1 -type d | wc -l)" -gt 300
		]])
		return true
	end

	-- Upstream's whole test suite, as Arch Linux runs it. It runs in
	-- parallel and is expected to fit CI's three-hour job on the large
	-- runner with the build; if it does not, run a subset of
	-- subdirectories (make check subdirs="...") here instead. Without the
	-- build flags that make tests fail for reasons other than glibc
	-- (-Werror=format-security stops some tests from building, -fno-plt
	-- fails 27 and -fexceptions one), with a long timeout for a loaded CI
	-- machine, and without the skipped tests above. make check fails on
	-- any failure not in known_test_failures.
	local skips, allowed = {}, {}
	for _, t in ipairs(skipped_tests) do
		table.insert(skips, string.format([[sed -i "/\b%s /d" "$SRC/%s"]], t[1], t[2]))
	end
	for _, t in ipairs(known_test_failures) do
		table.insert(allowed, t[1] .. " # " .. t[2])
	end
	sh.run(
		[[
		]] .. table.concat(skips, "\n") .. [[

		printf '%s\n' "$ALLOWED" > "$SRC/allowed-failures.txt"
		cd glibc-build
		sed -i 's/-Werror=format-security/-Wformat-security/' config.make
		sed -i '/CFLAGS/s/-fno-plt//' config.make
		sed -i '/CFLAGS/s/-fexceptions//' config.make
		export TIMEOUTFACTOR=16
		if ! make -O -j"$(nproc)" check > ../check.log 2>&1; then
			# What failed, then the end of each failed test's output.
			tail -n 60 ../check.log >&2
			if [ -f tests.sum ]; then
				grep -E '^(FAIL|ERROR|XPASS|UNRESOLVED):' tests.sum >&2 || true
				for t in $(sed -n 's/^FAIL: //p' tests.sum | head -n 60); do
					echo "--- $t" >&2
					tail -n 25 "$t.out" >&2 || true
				done
			fi
			exit 1
		fi
	]],
		{ SRC = src, ALLOWED = table.concat(allowed, "\n") }
	)

	-- Then the staged glibc, through its own loader (never the build
	-- machine's libraries): the version, iconv with the staged converters,
	-- the C.UTF-8 locale, a locale compiled with the staged localedef, the
	-- linker script and locale-gen.
	sh.run(
		[[
		L="$ROOT/usr/lib"
		run() { "$L/ld-linux-x86-64.so.2" --library-path "$L" "$@"; }
		run --verify "$ROOT/usr/bin/getconf"
		test "$(run "$ROOT/usr/bin/getconf" GNU_LIBC_VERSION)" = "glibc $VER"
		run "$L/libc.so.6" | grep -qF "release version $VER"
		grep -q '/usr/lib/libc.so.6' "$L/libc.so"
		test "$(printf 'caf\303\251' | GCONV_PATH="$L/gconv" run "$ROOT/usr/bin/iconv" -f UTF-8 -t ISO-8859-1 | od -An -tx1 | tr -d ' \n')" = 636166e9
		test "$(LOCPATH="$L/locale" LC_ALL=C.UTF-8 run "$ROOT/usr/bin/locale" charmap)" = UTF-8
		w="$(mktemp -d "$PWD/glibc-test.XXXXXX")"
		I18NPATH="$ROOT/usr/share/i18n" run "$ROOT/usr/bin/localedef" \
			-i de_DE -f UTF-8 "$w/de_DE.UTF-8"
		test "$(LOCPATH="$w" LC_ALL=de_DE.UTF-8 run "$ROOT/usr/bin/locale" decimal_point)" = ,
		rm -rf "$w"
		bash -n "$ROOT/usr/bin/locale-gen"
		grep -q '^#de_DE.UTF-8 UTF-8' "$ROOT/etc/locale.gen"
		test -d "$ROOT/etc/locale.gen.d"
		test ! -e "$ROOT/lib64"
	]],
		{ VER = version }
	)
	return true
end
