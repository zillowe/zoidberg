local version = ZOI.VERSION or "5.45.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream signs nothing. The sha256 of this tarball matches Arch Linux's
-- sha256sums.
local sha512 =
	"a8dc25e8175f67e029e15cbcfca1705165c1c4cb2dd37eaaaebffb61e3ba132d9519cd73ca5add4c3358a2b0b7a91e878279e8d0b72143ff2c287fce07e4659a"

-- As Fedora builds it for Tcl 9 (Rocky Linux 10's expect is for Tcl 8.6,
-- and Arch Linux's carries only four of these patches), all of Fedora's
-- patches (patches/, applied in its order):
--   bug fixes: log file permissions, a segfault matching more than the
--   buffer, a memory leak with -re, a log buffer overflow, a segfault with
--   Tcl stubs, a leaked descriptor, static analysis fixes, an exit from
--   the signal handler, and unbuffer passing bytes that are not UTF-8;
--   build: format-security, C99, the Tcl 9 API (CONST, _ANSI_ARGS_,
--   varargs, panic, Tcl_EvalTokens, allocation macros, Tcl_Size), and the
--   package in /usr/lib/tcl<version> with libexpect in /usr/lib;
--   the example scripts: random numbers, mkpasswd, telnet checks, su's
--   full path in passmass.
-- As Fedora: mkpasswd becomes mkpasswd-expect (whois has the more capable
-- mkpasswd; Arch Linux renames it too), cryptdir, decryptdir and
-- autopasswd are left out (Linux has no crypt command). The Tk scripts
-- (multixterm, tknewsbiff, tkpasswd, xpstat) go into the tk sub-package,
-- which needs core/tk (Fedora's expectk; Arch Linux ships them in expect
-- without Tk).

metadata({
	name = "expect",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A tool for automating interactive applications",
	website = "https://core.tcl-lang.org/expect/index",
	license = "LicenseRef-Expect-Public-Domain",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Don Libes (NIST) and the Expect contributors",
		website = "https://core.tcl-lang.org/expect/index",
	},
	sub_packages = { "main", "tk" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"autoexpect",
			"dislocate",
			"expect",
			"ftp-rfc",
			"kibitz",
			"lpunlock",
			"mkpasswd-expect",
			"passmass",
			"rftp",
			"rlogin-cwd",
			"timed-read",
			"timed-run",
			"unbuffer",
			"weather",
			"xkibitz",
		},
		tk = { "multixterm", "tknewsbiff", "tkpasswd", "xpstat" },
	},
	sub_provides = {
		main = { "libexpect5.45.4.so" },
		tk = {},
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
			commands = { "expect" },
			hints = { dnf = "expect", pacman = "expect", apt = "expect" },
		},
		tk = {
			commands = { "multixterm" },
			hints = { dnf = "expectk", pacman = "expect", apt = "expect" },
		},
	},
	tags = { "c", "tcl", "cli", "testing", "automation" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/project/expect/Expect/" .. version .. "/expect" .. version .. ".tar.gz",
				"https://prdownloads.sourceforge.net/expect/expect" .. version .. ".tar.gz",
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
					-- configure is made again: the package path patch
					-- changes configure.in.
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/patchelf",
					"zoi:@core/tcl",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/tcl",
				},
			},
			tk = {
				required = {
					"zoi:@core/expect",
					"zoi:@core/tcl",
					"zoi:@core/tk",
				},
			},
		},
	},
})

local src = "expect" .. version
-- The Tk scripts and their manual pages (the tk sub-package); tkpasswd and
-- xpstat have none.
local tk_files = {
	"usr/bin/multixterm",
	"usr/bin/tknewsbiff",
	"usr/bin/tkpasswd",
	"usr/bin/xpstat",
	"usr/share/man/man1/multixterm.1",
	"usr/share/man/man1/tknewsbiff.1",
}

-- Fedora's patches, in its order, with their -p levels.
local patches = {
	{ "expect-5.43.0-log_file.patch", 1 },
	{ "expect-5.43.0-pkgpath.patch", 1 },
	{ "expect-5.45-man-page.patch", 1 },
	{ "expect-5.45-match-gt-numchars-segfault.patch", 1 },
	{ "expect-5.45-re-memleak.patch", 1 },
	{ "expect-5.45-exp-log-buf-overflow.patch", 1 },
	{ "expect-5.45-segfault-with-stubs.patch", 1 },
	{ "expect-5.45-fd-leak.patch", 1 },
	{ "expect-5.45.4-unification-of-usage-and-man-page.patch", 1 },
	{ "expect-5.45.4-covscan-fixes.patch", 1 },
	{ "expect-5.45-format-security.patch", 0 },
	{ "expect-configure-c99.patch", 1 },
	{ "expect-c99.patch", 1 },
	{ "expect-5.45.4-tcl9-const.patch", 1 },
	{ "expect-5.45.4-tcl9-ansi-args.patch", 1 },
	{ "expect-5.45.4-tcl9-varargs.patch", 1 },
	{ "expect-5.45.4-tcl9-panic.patch", 1 },
	{ "expect-5.45.4-tcl9-eval-tokens.patch", 1 },
	{ "expect-5.45.4-tcl9-alloc.patch", 1 },
	{ "expect-5.45.4-tcl9-size.patch", 1 },
	{ "expect-5.45.4-exit-sighandler.patch", 1 },
	{ "expect-5.32.2-random.patch", 1 },
	{ "expect-5.45-mkpasswd-dash.patch", 1 },
	{ "expect-5.45-check-telnet.patch", 1 },
	{ "expect-5.45-passmass-su-full-path.patch", 1 },
	{ "expect-5.45-mkpasswd-man.patch", 1 },
	{ "expect-5.45.4-tcl9-mkpasswd.patch", 1 },
	{ "expect-5.45.4-tcl9-unbuffer.patch", 1 },
}

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run(
				[[cd "$SRC" && patch -Np"$LEVEL" -i "$PKGLUADIR/patches/$PATCH"]],
				{ SRC = src, PATCH = p[1], LEVEL = tostring(p[2]) }
			)
		end
		-- As Fedora: configure and the test suite's configure made again.
		sh.run(
			[[
			cd "$SRC"
			aclocal
			autoconf
			(cd testsuite && autoconf -I..)
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- gnu17, as Arch Linux and Fedora: expect's K&R-style code does not
		-- build as C23, GCC 15's default. Tcl's private headers are in
		-- /usr/include (tcl's install-private-headers). The exec prefix is
		-- given, as Tcl's configure scripts otherwise take Tcl's own.
		sh.run(
			[[
			cd "$SRC"
			export CFLAGS="${CFLAGS:-} -std=gnu17"
			./configure --prefix=/usr --exec-prefix=/usr --mandir=/usr/share/man \
				--with-tcl=/usr/lib --with-tclinclude=/usr/include --enable-shared
			# The Makefile runs Tcl with the script library of its source tree:
			# use the installed one.
			lib="$(echo 'puts [info library]' | tclsh)"
			test -f "$lib/init.tcl"
			sed -i "s|TCL_LIBRARY=\`[^\`]*\`|TCL_LIBRARY=$lib|" Makefile
			grep -q "TCL_LIBRARY=$lib " Makefile
		]],
			{ SRC = src }
		)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	autotools.install(src)
	sh.run([[
		cd "$ROOT/usr"
		# As Fedora: the library beside the others (the package's
		# pkgIndex.tcl loads it from there), linked as -lexpect, and no
		# run path to the build's directories.
		tcldir="$(echo lib/tcl*/expect*)"
		mv "$tcldir"/libexpect*.so lib/
		ln -s "$(basename lib/libexpect*.so)" lib/libexpect.so
		patchelf --remove-rpath lib/libexpect5*.so bin/expect

		# Scripts left out (see the top of the recipe).
		for f in cryptdir decryptdir autopasswd; do
			rm -f "bin/$f" "share/man/man1/$f.1"
		done
		mv bin/mkpasswd bin/mkpasswd-expect
		mv share/man/man1/mkpasswd.1 share/man/man1/mkpasswd-expect.1
		sed -i 's/mkpasswd/mkpasswd-expect/g;s/MKPASSWD/MKPASSWD-EXPECT/g' share/man/man1/mkpasswd-expect.1
		sed -i 's/mkpasswd/mkpasswd-expect/g' bin/mkpasswd-expect
	]])
	if sub == "tk" then
		files.keep(tk_files)
	else
		files.remove(tk_files)
	end
	zlicense(src .. "/README")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "tk" then
		-- The scripts need a display: check that they are there, with
		-- the manual pages, and load Tk.
		sh.run([[
			for f in multixterm tknewsbiff tkpasswd xpstat; do
				test -x "$ROOT/usr/bin/$f"
			done
			test -f "$ROOT/usr/share/man/man1/multixterm.1"
			test -f "$ROOT/usr/share/man/man1/tknewsbiff.1"
			grep -q 'package require Tk' "$ROOT/usr/bin/multixterm"
		]])
		return true
	end
	-- Upstream's test suite, as Arch Linux and Fedora run it, then the
	-- staged expect drives an interactive program, and Tcl loads the
	-- staged package.
	sh.run([[make -C "$SRC" test 2>&1 | tee expect-tests.log]], { SRC = src })
	-- all.tcl reports failures without failing: its summary must show none.
	sh.run([[
		awk '$1 == "all.tcl:" && $2 == "Total" { found = 1; if ($9 != 0) bad = 1 }
			END { exit !found || bad }' expect-tests.log
	]])
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/expect" -v | grep -F "$VER"
		cat > ask.sh <<'SH'
#!/bin/sh
printf 'name? '
read -r name
echo "hello, $name"
SH
		chmod +x ask.sh
		"$ROOT/usr/bin/expect" -c '
			spawn ./ask.sh
			expect "name? "
			send "zoi\r"
			expect {
				"hello, zoi" { exit 0 }
				timeout { exit 1 }
				eof { exit 1 }
			}
		'
		test ! -e "$ROOT/usr/bin/multixterm"
		echo 'puts [package require Expect]' |
			TCLLIBPATH="$(echo "$ROOT"/usr/lib/tcl[0-9]*)" tclsh | grep -Fx "$VER"
	]],
		{ VER = version }
	)
	return true
end
