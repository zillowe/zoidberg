local version = ZOI.VERSION or "1.18.0"
-- Doxygen releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD (Arch Linux builds GitHub's archive of the tag;
-- this is the release tarball).
local sha512 = "c5f009ed91394870940aeb21d1094f7e610324f8e0f07b232fb9399040b083fc7a0be8c90dee484ccc3d38bf00f204a01484e0e2f5a63b62d2fb97337840b746"

metadata({
	name = "doxygen",
	repo = "core",
	version = version,
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/llvm:clang",
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/flex",
					"zoi:@core/fmt",
					"zoi:@core/gcc",
					"zoi:@core/llvm",
					"zoi:@core/make",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://doxygen.nl/files/doxygen-$VER.src.tar.gz" -o "doxygen-$VER.src.tar.gz"
		echo "$SHA512  doxygen-$VER.src.tar.gz" | sha512sum -c -
		tar -xf "doxygen-$VER.src.tar.gz"
		# Around a flex 2.7.9 bug (see the patch).
		patch -d "doxygen-$VER" -Np1 -i "$PKGLUADIR/patches/0001-scanner-avoid-eof-rule-sharing-an-action.patch"
	]],
		opts
	)
end

function build()
	-- As Arch Linux (libclang, and the system spdlog, SQLite and fmt),
	-- without doxywizard (a Qt GUI) and the manual (LaTeX, Ghostscript and
	-- Graphviz; Arch's doxygen-docs).
	cmd(
		[[
		cmake -B build -S "doxygen-$VER" -W no-dev \
			-DCMAKE_BUILD_TYPE:STRING=None \
			-DCMAKE_INSTALL_PREFIX:PATH=/usr \
			-Dbuild_doc:BOOL=OFF \
			-Dbuild_wizard:BOOL=OFF \
			-Duse_sys_spdlog:BOOL=ON \
			-Duse_sys_sqlite3:BOOL=ON \
			-Duse_sys_fmt:BOOL=ON \
			-Duse_libclang:BOOL=ON
		cmake --build build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		DESTDIR="$ROOT" cmake --install build
		# The man page, which upstream installs only with the manual.
		install -D -m644 "doxygen-$VER/doc/doxygen.1" "$ROOT/usr/share/man/man1/doxygen.1"
	]],
		opts
	)
	zlicense("doxygen-" .. version .. "/LICENSE")
end

function test()
	cmd([[LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/doxygen" --version | grep -F "$VER"]], opts)
	return true
end
