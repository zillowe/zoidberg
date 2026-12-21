-- NOTE: libtool must be rebuilt (revision bump) with each new GCC version.
local version = ZOI.VERSION or "2.6.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"7517648aaa704a87a35ce23c47dd6415c1ac81056aadb076960cd93c0ee31c431ab95aa85a4cc1eaaee1dcf860a90898fb6514f0bb4aa70b940757c8301260cf"
-- Release signing key (Ileana Dumitrescu), from upstream's keyring.
local signing_key = "FA26CA784BE188927F22B99F6570EA01146F7354"

-- As Arch Linux builds it (libtool with libltdl; no 32-bit lib32-libltdl),
-- with upstream's test suite as Arch runs it (gfortran for its Fortran
-- tests, Arch's checkdepends).

metadata({
	name = "libtool",
	repo = "core",
	version = version,
	revision = "8",
	debug = { sub_package = true },
	description = "A generic library support script",
	website = "https://www.gnu.org/software/libtool",
	license = "GPL-2.0-or-later WITH Libtool-exception AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "libtool", "libtoolize" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libltdl.so.7" },
		hints = { dnf = "libtool-ltdl", pacman = "libtool" },
	},
	tags = { "shell", "build-tool", "autoconf" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/libtool/libtool-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/libtool/libtool-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/libtool/libtool-" .. version .. ".tar.xz",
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
					-- Arch packaging assumes the base-devel group
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					-- the test suite's Fortran tests; libgfortran needs
					-- libquadmath, which gcc's libgfortran part declares only
					-- from gcc 16.2.0-6 on
					"zoi:@core/gcc:gcc-fortran",
					"zoi:@core/gcc:libquadmath",
					"zoi:@core/m4",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/tar",
		},
	},
})

local src = "libtool-" .. version

function build()
	-- As Arch Linux: the run-time search path covers /usr/lib32 too.
	autotools.configure(src, { "lt_cv_sys_lib_dlsearch_path_spec=/usr/lib /usr/lib32" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		rm -f "$ROOT/usr/share/info/dir"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]])
	zlicense(src .. "/COPYING")
	-- libltdl is LGPL-2.1-or-later.
	zlicense(src .. "/libltdl/COPYING.LIB")
end

function test()
	-- Upstream's test suite (autotest), as Arch Linux runs it, in parallel;
	-- then the staged libtool builds a shared library and a program that
	-- links it.
	sh.run([[make -C "$SRC" check gl_public_submodule_commit= TESTSUITEFLAGS="-j$(nproc)"]], { SRC = src })
	sh.run(
		[[
		lt="$ROOT/usr/bin/libtool"
		"$lt" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/libtool-test.XXXXXX")"
		cd "$w"
		printf 'int twice(int x) { return 2 * x; }\n' > lib.c
		printf 'int twice(int);\nint main(void) { return twice(21) == 42 ? 0 : 1; }\n' > main.c
		"$lt" --tag=CC --mode=compile gcc -c lib.c
		"$lt" --tag=CC --mode=link gcc -o libzoi.la lib.lo -rpath "$w/inst"
		"$lt" --tag=CC --mode=compile gcc -c main.c
		"$lt" --tag=CC --mode=link gcc -o main main.lo libzoi.la
		"$lt" --mode=execute ./main
		test -e .libs/libzoi.so.0
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
