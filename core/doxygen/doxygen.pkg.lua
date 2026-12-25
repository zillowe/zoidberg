local version = ZOI.VERSION or "1.18.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- Doxygen releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD (Arch Linux builds GitHub's archive of the tag;
-- this is the release tarball).
local sha512 =
	"c5f009ed91394870940aeb21d1094f7e610324f8e0f07b232fb9399040b083fc7a0be8c90dee484ccc3d38bf00f204a01484e0e2f5a63b62d2fb97337840b746"

-- As Arch Linux builds it (libclang, and the system spdlog, SQLite and
-- fmt), with upstream's tests as Arch runs them and Arch's patch updating
-- test 009's expected output (patches/0002), without doxywizard (the Qt
-- GUI, built from this source by @main/kde/doxywizard: building it here
-- would be a build cycle with qt6-base) and the manual (LaTeX, Ghostscript and Graphviz; Arch's doxygen-docs).
-- Rocky Linux (1.13.2) runs the same tests.

metadata({
	name = "doxygen",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Documentation system for C++, C, Java, IDL and PHP",
	website = "https://www.doxygen.nl/",
	git = "https://github.com/doxygen/doxygen",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dimitri van Heesch",
		website = "https://www.doxygen.nl/",
	},
	bins = { "doxygen" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "doxygen" },
		hints = { dnf = "doxygen", pacman = "doxygen" },
	},
	tags = { "cpp", "cli", "documentation" },
	sources = {
		{
			url = "https://doxygen.nl/files/doxygen-" .. version .. ".src.tar.gz",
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
					"zoi:@core/llvm:clang",
					"zoi:@core/cmake",
					"zoi:@core/flex",
					"zoi:@core/fmt",
					"zoi:@core/gcc",
					-- xmllint, which the tests check their output with
					"zoi:@core/libxml2",
					"zoi:@core/llvm",
					"zoi:@core/ninja",
					"zoi:@core/python",
					"zoi:@core/spdlog",
					"zoi:@core/sqlite",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fmt",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/llvm:clang-libs",
			"zoi:@core/llvm:libs",
			"zoi:@core/spdlog",
			"zoi:@core/sqlite",
		},
	},
})

local src = "doxygen-" .. version

function prepare()
	-- 0001: around a flex 2.7.9 bug (see the patch). 0002: Arch Linux's
	-- update of test 009's expected output.
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/0001-scanner-avoid-eof-rule-sharing-an-action.patch"
		patch -Np1 -i "$PKGLUADIR/patches/0002-test-009-bug.patch"
	]],
		{ SRC = src }
	)
end

function build()
	cmake.configure(src, "build", {
		"-Wno-dev",
		"-Dbuild_doc=OFF",
		"-Dbuild_wizard=OFF",
		"-Duse_sys_spdlog=ON",
		"-Duse_sys_sqlite3=ON",
		"-Duse_sys_fmt=ON",
		"-Duse_libclang=ON",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	-- The man page, which upstream installs only with the manual.
	sh.run([[install -Dm644 "$SRC/doc/doxygen.1" "$ROOT/usr/share/man/man1/doxygen.1"]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests, as Arch Linux runs them (doxygen on each sample
	-- source, its XML compared with the expected output); then the staged
	-- doxygen documents a small C file. Not 012_cite: \cite runs bibtex, which
	-- is in TeX Live (Arch builds with it), and Zoidberg does not package it.
	cmake.test("build", { "-E", "012_cite" })
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/doxygen" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/doxygen-test.XXXXXX")"
		cd "$w"
		cat > zoi.h <<'C'
/** @file zoi.h */
/** Adds two numbers. @param a first @param b second @return the sum */
int zoi_add(int a, int b);
C
		printf 'INPUT = zoi.h\nGENERATE_HTML = NO\nGENERATE_LATEX = NO\nGENERATE_XML = YES\nQUIET = YES\n' > Doxyfile
		"$ROOT/usr/bin/doxygen" Doxyfile
		grep -q 'zoi_add' xml/zoi_8h.xml
		grep -q 'Adds two numbers' xml/zoi_8h.xml
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
