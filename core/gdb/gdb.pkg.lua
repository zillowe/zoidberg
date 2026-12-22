local version = ZOI.VERSION or "18.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The GNU release tarball; the hash matches Gentoo's Manifest (sha512) and
-- Arch Linux's PKGBUILD (b2). The release signature (Joel Brobecker,
-- F40ADB902B24264AA42E50BF92EDB04BFF325CF3, as Arch Linux checks it) is
-- not checked: that DSA key is bound with SHA-1 self-signatures, which Zoi's
-- OpenPGP policy rejects.
local sha512 =
	"e7079ad31e6176391a4d278c85a668cc92c13c8dc1f4937f3d4438f9dc7afdbb12083af7f86e17e854b3d23c3ceff80c63bdbbc8e18b0cf9962656f75ab8b5a0"

-- The GNU Debugger, as Arch Linux builds it: every target architecture, the
-- TUI, Python scripting, the system's readline, a system gdbinit in
-- /etc/gdb and debuginfod (elfutils), without Guile scripting; with Arch's
-- patch (patches/, upstream commit 341175e0: no crash on Rust legacy names
-- in .gdb_index). Split as Arch's gdb and gdb-common (the data directory:
-- the Python modules, system call lists and syscall XML). Source lines are
-- highlighted with GNU Source-highlight (@core/source-highlight), as Arch;
-- Python's Pygments, when installed, is the fallback for languages it
-- lacks. Beyond Arch, as Fedora: Intel Processor Trace through libipt
-- (@core/libipt), for `record btrace pt` (instruction and call history
-- from the CPU's trace). LTTng-UST (@main/lttng-ust) has no use here:
-- gdbserver's --with-ust targets the old UST 0.x API (ust/ust.h), which
-- LTTng-UST 2 no longer provides, and no current distribution enables it.

metadata({
	name = "gdb",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "The GNU Debugger",
	website = "https://www.gnu.org/software/gdb/",
	git = "https://sourceware.org/git/binutils-gdb.git",
	license = "GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Free Software Foundation and the GDB developers",
		website = "https://www.gnu.org/software/gdb/",
	},
	-- main: gdb, gdbserver, gcore, gdb-add-index, gstack, their manual
	--       pages and manual, the JIT reader header and /etc/gdb/gdbinit
	-- common: the data directory, /usr/share/gdb (Arch's gdb-common, shared
	--         with cross debuggers)
	sub_packages = { "main", "common" },
	main_subs = { "main", "common" },
	sub_bins = {
		main = { "gcore", "gdb", "gdb-add-index", "gdbserver", "gstack" },
		common = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/gdb/gdbinit" },
		common = {},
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
			commands = { "gdb" },
			hints = { dnf = "gdb", pacman = "gdb", apt = "gdb" },
		},
	},
	tags = { "c++", "cli", "debugger", "devel", "gnu" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/gdb/gdb-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/gdb/gdb-" .. version .. ".tar.xz",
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
					"zoi:@core/bash",
					"zoi:@core/elfutils",
					"zoi:@core/elfutils:debuginfod",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/gmp",
					-- Intel Processor Trace (record btrace pt)
					"zoi:@core/libipt",
					"zoi:@core/make",
					"zoi:@core/mpfr",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/readline",
					"zoi:@core/source-highlight:dev",
					"zoi:@core/texinfo",
					"zoi:@core/xxhash",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/elfutils:debuginfod",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/expat",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/gdb:common",
					"zoi:@core/glibc",
					"zoi:@core/gmp",
					"zoi:@core/libipt",
					"zoi:@core/mpfr",
					"zoi:@core/ncurses",
					"zoi:@core/python",
					"zoi:@core/readline",
					-- highlighting of source lines
					"zoi:@core/source-highlight",
					"zoi:@core/xxhash",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
				optional = {
					"zoi:@core/python/pygments:for highlighting source lines Source-highlight has no language for",
				},
			},
			common = {
				required = {
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "gdb-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- Options follow Arch Linux's PKGBUILD.
		sh.run(
			[[
			mkdir -p build
			cd build
			"../$SRC/configure" \
				--prefix=/usr \
				--disable-nls \
				--enable-source-highlight \
				--enable-tui \
				--enable-targets=all \
				--enable-languages=all \
				--enable-multilib \
				--enable-interwork \
				--without-guile \
				--with-debuginfod \
				--with-intel-pt \
				--with-system-readline \
				--with-system-zlib \
				--with-python=/usr/bin/python \
				--with-system-gdbinit=/etc/gdb/gdbinit
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "common" then
		sh.run([[make -C build/gdb/data-directory DESTDIR="$ROOT" install]])
	else
		-- Only gdb and gdbserver: the libraries of the shared source tree
		-- (bfd, opcodes, libiberty) come from binutils.
		sh.run([[
			make -C build/gdb DESTDIR="$ROOT" install
			make -C build/gdbserver DESTDIR="$ROOT" install
			# The system gdbinit (empty, for the administrator).
			install -dm755 "$ROOT/etc/gdb"
			touch "$ROOT/etc/gdb/gdbinit"
		]])
		-- The data directory is in common; the info directory file is
		-- made by install-info at installation.
		files.remove({ "usr/share/gdb" })
		sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	end

	zlicense(src .. "/COPYING3")
	zlicense(src .. "/COPYING3.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite (DejaGnu, many hours) is not run, as Arch
		-- Linux; the staged gdb, with the data directory of the build,
		-- debugs a program: a breakpoint, a backtrace, a local variable and
		-- the Python API.
		sh.run(
			[[
			"$ROOT/usr/bin/gdb" --version | grep -F "$VER"
			"$ROOT/usr/bin/gdb" --configuration | grep -q -- '--with-python'
			"$ROOT/usr/bin/gdb" --configuration | grep -q -- '--enable-source-highlight'
			"$ROOT/usr/bin/gdb" --configuration | grep -q -- '--with-intel-pt'
			readelf -d "$ROOT/usr/bin/gdb" | grep -q 'libipt'
			w="$(mktemp -d "$PWD/gdb-test.XXXXXX")"
			cat > "$w/t.c" <<'C'
static int square(int x)
{
	int y = x * x;
	return y;
}
int main(void)
{
	return square(7) == 49 ? 0 : 1;
}
C
			gcc -g -O0 "$w/t.c" -o "$w/t"
			"$ROOT/usr/bin/gdb" -nx -batch --data-directory=build/gdb/data-directory \
				-ex 'break square' -ex run -ex 'bt' -ex 'finish' \
				-ex 'python print("py:", gdb.selected_frame().name())' \
				"$w/t" > "$w/out" 2>&1
			grep -q 'square (x=7)' "$w/out"
			grep -q 'Value returned is .* = 49' "$w/out"
			grep -q 'py: main' "$w/out"
			rm -rf "$w"
		]],
			{ VER = version }
		)
	elseif sub == "common" then
		sh.run([[
			test -f "$ROOT/usr/share/gdb/python/gdb/__init__.py"
			ls "$ROOT"/usr/share/gdb/syscalls/*.xml >/dev/null
		]])
	end
	return true
end
