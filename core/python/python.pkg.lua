local version = ZOI.VERSION or "3.14.11"
local sha512 = "73312fae8029ac6c1717eac8cb56260810da3ac7820ef5f47df9feb0fba802b515e92a2fb313ba2c7aa7da44a55e7b783a88c9cb922dc1c5c92310b1264456e5"
-- Python 3.14 releases are signed with Sigstore only (PGP signatures stopped
-- with 3.14), which Zoi cannot verify. The hash was taken from Gentoo's
-- Manifest (which checks the .sigstore bundle); the pinned hash is the trust
-- anchor.

-- 135 packages depend on python: the 77 modules nested under core/python/,
-- and meson, ninja, gcc, glibc, systemd, llvm, rust, nodejs, glib2 and
-- others. The ABI (3.14, shared libpython) and the paths
-- (/usr/lib/python3.14, its site-packages) stay as they are.
metadata({
	name = "python",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "The Python programming language",
	website = "https://www.python.org/",
	license = "PSF-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Python Software Foundation",
		website = "https://www.python.org/",
	},
	bins = {
		"idle",
		"idle3",
		"idle3.14",
		"pydoc",
		"pydoc3",
		"pydoc3.14",
		"python",
		"python-config",
		"python3",
		"python3-config",
		"python3.14",
		"python3.14-config",
	},
	provides = { "python3", "python-externally-managed" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	quiet = { "build" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpython3.14.so.1.0" },
		hints = { dnf = "python3.14-libs", pacman = "python" },
	},
	tags = { "c", "runtime", "interpreter", "python" },
	sources = {
		{
			url = "https://www.python.org/ftp/python/" .. version .. "/Python-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
		{
			-- The names of OpenSSL 4's errors, which the commit of
			-- patches/python-openssl-4.patch adds.
			url = "https://raw.githubusercontent.com/python/cpython/b2bb04cd5bb08c095a7f7e484a53b30ef2c2475d/Modules/_ssl_data_40.h",
			name = "_ssl_data_40.h",
			sha512 = "05f77fdefab78aaf09648b0d2e397b1883619d16ab353f30b1e35865da75b3b6e259790574199b9160c6d51987f47e1d2252d0be4c958aa9ee044d99ce38b8fc",
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- BlueZ's headers, for AF_BLUETOOTH sockets (as Arch Linux's
					-- bluez-libs; nothing is linked).
					"zoi:@core/bluez:dev",
					"zoi:@core/bzip2",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/gdbm",
					"zoi:@core/libffi",
					"zoi:@core/make",
					"zoi:@core/mpdecimal",
					"zoi:@core/ncurses",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/readline",
					"zoi:@core/sqlite",
					"zoi:@core/tar",
					-- tkinter (_tkinter links libtcl and libtk; Tk's headers
					-- include Xlib's)
					"zoi:@core/tcl",
					"zoi:@core/tk",
					"zoi:@core/tzdata",
					"zoi:@core/util-linux:libs",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bzip2",
			"zoi:@core/expat",
			"zoi:@core/gdbm",
			"zoi:@core/glibc",
			"zoi:@core/libffi",
			"zoi:@core/mpdecimal",
			"zoi:@core/ncurses",
			"zoi:@core/openssl",
			"zoi:@core/readline",
			"zoi:@core/sqlite",
			"zoi:@core/tzdata",
			"zoi:@core/util-linux:libs",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
		-- As Arch Linux: _tkinter is built, Tk is optional.
		optional = {
			-- _tkinter links both.
			"zoi:@core/tcl: tkinter and IDLE, with Tk",
			"zoi:@core/tk: tkinter and IDLE",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, PYVER = version:match("^(%d+%.%d+)") },
}

function prepare()
	cmd(
		[[
		cd "Python-$VER"

		# Use the system expat and libmpdec, not the copies in the tarball.
		rm -r Modules/expat
		rm -r Modules/_decimal/libmpdec

		# Build with POSIX 2024 (upstream commit 927eb448, as Arch Linux).
		patch -Np1 -i "$PKGLUADIR/patches/python-posix-2024.patch"
		# OpenSSL 4 support, from the 3.14 branch after 3.14.11 (commit
		# b2bb04cd, gh-146207 and gh-148292), without its generated table,
		# changelog and CI. Without it 3.14 doesn't build against OpenSSL 4,
		# and reading from a server that ends by closing the connection fails.
		patch -Np1 -i "$PKGLUADIR/patches/python-openssl-4.patch"
		cp ../_ssl_data_40.h Modules/
		# CVE-2025-15367 (gh-143923): poplib sent commands with control
		# characters, letting them inject further POP3 commands. Rocky
		# Linux 10's fix (python3.14 00475); 3.14.11 does not have it.
		patch -Np1 -i "$PKGLUADIR/patches/python-cve-2025-15367.patch"
	]],
		opts
	)
end

function build()
	-- --enable-optimizations (PGO) is not used: the profiling run of the
	-- test suite makes the build several times slower in CI.
	-- tk.pc also requires xft and fontconfig, which _tkinter doesn't use:
	-- naming the libraries keeps configure from leaving it out without them.
	cmd(
		[[
		cd "Python-$VER"
		. /usr/lib/tclConfig.sh
		. /usr/lib/tkConfig.sh
		TCLTK_LIBS="$TK_LIB_FLAG $TCL_LIB_FLAG" ./configure --prefix=/usr \
			--enable-shared \
			--with-computed-gotos \
			--with-lto \
			--enable-ipv6 \
			--with-system-expat \
			--with-dbmliborder=gdbm:ndbm \
			--with-system-libmpdec \
			--enable-loadable-sqlite-extensions \
			--without-ensurepip \
			--with-tzpath=/usr/share/zoneinfo
		make -j"$(nproc)"
		# Python only mentions a module it could not build.
		ls Modules/_tkinter.*.so
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Python-$VER"
		make DESTDIR="$ROOT" install

		ln -s python3 "$ROOT/usr/bin/python"
		ln -s python3-config "$ROOT/usr/bin/python-config"
		ln -s idle3 "$ROOT/usr/bin/idle"
		ln -s pydoc3 "$ROOT/usr/bin/pydoc"
		ln -s "python$PYVER.1" "$ROOT/usr/share/man/man1/python.1"

		install -dm755 "$ROOT/usr/lib/python$PYVER/Tools/i18n" "$ROOT/usr/lib/python$PYVER/Tools/scripts"
		install -m755 Tools/i18n/msgfmt.py Tools/i18n/pygettext.py "$ROOT/usr/lib/python$PYVER/Tools/i18n/"
		install -m755 Tools/scripts/README Tools/scripts/*.py "$ROOT/usr/lib/python$PYVER/Tools/scripts/"

		# PEP 668: system site-packages are managed by Zoi.
		install -Dm644 "$PKGLUADIR/files/EXTERNALLY-MANAGED" -t "$ROOT/usr/lib/python$PYVER/"

		# The regression test suite is not shipped (Arch splits it into
		# python-tests), nor IDLE's.
		rm -r "$ROOT/usr/lib/python$PYVER/test" \
			"$ROOT/usr/lib/python$PYVER/idlelib/idle_test"
	]],
		opts
	)
	zlicense("Python-" .. version .. "/LICENSE")
end

function test()
	-- Upstream's test suite from the build tree, as Arch Linux's check()
	-- runs it: at most 16 workers, Arch's exclusions (Tk, which hangs or
	-- fails there and needs an X server here; test_pyexpat, test_socket, test_unittest and test_ssl, which
	-- Arch finds flaky or broken in package builds), and every resource
	-- but the network (the CI job may have none) and the CPU-heavy ones,
	-- to fit the job's time. -W prints what a test that fails says.
	--
	-- Then the staged python (with its own libpython and standard
	-- library): the extension modules for every library it is built
	-- against (_tkinter against the build's Tcl/Tk, AF_BLUETOOTH), and a
	-- virtual environment.
	cmd(
		[[
		(
			cd "Python-$VER"
			jobs="$(nproc)"
			[ "$jobs" -gt 16 ] && jobs=16
			LD_LIBRARY_PATH="$PWD" LC_CTYPE=C.UTF-8 ./python -m test.regrtest \
				-j "$jobs" -W -u all,-network,-urlfetch,-cpu --timeout 1200 \
				-x test_tk test_ttk test_ttk.test_widgets test_tkinter \
				test_pyexpat test_socket test_unittest test_ssl
		)
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		P="$ROOT/usr/bin/python3"
		test "$("$P" -c 'import platform; print(platform.python_version())')" = "$VER"
		test -f "$ROOT/usr/lib/python$PYVER/EXTERNALLY-MANAGED"
		test -f "$ROOT/usr/lib/python$PYVER/idlelib/idle.py"
		w="$(mktemp -d "$PWD/python-test.XXXXXX")"
		cat > "$w/t.py" <<'PY'
import bz2, ctypes, ctypes.util, dbm.gnu, decimal, hashlib, lzma, readline
import socket, sqlite3, ssl, sysconfig, tkinter, uuid, zlib, zoneinfo
import xml.parsers.expat
from compression import zstd

assert ssl.OPENSSL_VERSION.startswith("OpenSSL "), ssl.OPENSSL_VERSION
ssl.create_default_context()
con = sqlite3.connect(":memory:")
assert con.execute("select sqlite_version(), 6 * 7").fetchone()[1] == 42
libc = ctypes.CDLL(ctypes.util.find_library("c") or "libc.so.6")
assert libc.strlen(b"zoidberg") == 8
data = b"zoi" * 1000
for mod in (bz2, lzma, zlib, zstd):
    assert mod.decompress(mod.compress(data)) == data, mod.__name__
assert decimal.__libmpdec_version__
assert decimal.Decimal("1.1") + decimal.Decimal("2.2") == decimal.Decimal("3.3")
assert hashlib.sha3_256(b"").hexdigest().startswith("a7ffc6f8")
seen = []
p = xml.parsers.expat.ParserCreate()
p.StartElementHandler = lambda name, attrs: seen.append(name)
p.Parse("<zoi><berg/></zoi>", True)
assert seen == ["zoi", "berg"]
assert zoneinfo.ZoneInfo("Europe/Berlin").key == "Europe/Berlin"
assert sysconfig.get_path("purelib").endswith("/usr/lib/python3.14/site-packages")
assert uuid.uuid4().version == 4
assert tkinter.TkVersion >= 9.0, tkinter.TkVersion
assert hasattr(socket, "AF_BLUETOOTH") and hasattr(socket, "BTPROTO_RFCOMM")
print("ok")
PY
		test "$("$P" "$w/t.py")" = ok
		"$P" -m venv --without-pip "$w/venv"
		"$w/venv/bin/python" -c 'import sys; assert sys.prefix != sys.base_prefix; print("venv")' | grep -qx venv
		rm -rf "$w"
	]],
		opts
	)
	return true
end
