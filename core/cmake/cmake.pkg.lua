local version = ZOI.VERSION or "4.5.1"
local sh = REQUIRE("sh")
-- Upstream signs a SHA-256 list of the release files rather than each file;
-- the recipe checks that signature, the tarball against the list, and both
-- pinned hashes.
local sha512 = "f1c1eeece7cad3ac92632460528a0d2fb53e3a4cc2c06dfabe9e237c5e337db637463a3418567f4b0a31278f7a65c3a5f0904e2e181a2b3477205444f59e6ee0"
-- The signed SHA-256 list of this release.
local sums_sha512 = "40794f910ded0a5e615ca61e42e052a13036b8751e91da2922b78f4f9bd48370848aaeb74b13c8239acb2003fd06ef352a5765941465a9ea0e0cd9cfecfa407c"
-- Release signing key (Brad King), CMake's release manager; listed as a
-- valid key by Arch Linux.
local signing_key = "CBA23971357C2E6590D9EFD3EC8FEF3A7BFB4EDA"

-- As Arch Linux builds it: the system's libraries and Sphinx-built manual
-- pages and HTML manual, without the Qt GUI: cmake-gui is built from this
-- source by @main/kde/cmake-gui (qt6-base builds with CMake, so building
-- it here would be a build cycle). CMake's own test suite runs as Rocky
-- Linux runs it. Rocky's one patch (FindRuby's vendor paths for Red Hat's
-- Ruby) is not needed.

metadata({
	name = "cmake",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A cross-platform open-source make system",
	website = "https://cmake.org/",
	git = "https://gitlab.kitware.com/cmake/cmake",
	license = "BSD-3-Clause AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kitware",
		website = "https://cmake.org/",
	},
	bins = { "cmake", "ccmake", "cpack", "ctest" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cmake" },
		hints = { dnf = "cmake", pacman = "cmake" },
	},
	tags = { "cpp", "build-tool", "cmake" },
	sources = {
		{
			url = "https://github.com/Kitware/CMake/releases/download/v" .. version .. "/cmake-" .. version .. ".tar.gz",
			sha512 = sha512,
			keep = true,
		},
		{
			url = "https://github.com/Kitware/CMake/releases/download/v" .. version .. "/cmake-" .. version .. "-SHA-256.txt",
			sha512 = sums_sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cppdap",
					"zoi:@core/curl",
					"zoi:@core/expat",
					"zoi:@core/gcc",
					"zoi:@core/jsoncpp",
					"zoi:@core/libarchive",
					"zoi:@core/libuv",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					-- the Ninja generator's tests
					"zoi:@core/ninja",
					"zoi:@core/nlohmann-json",
					"zoi:@core/python/sphinx",
					"zoi:@core/rhash",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/cppdap",
			"zoi:@core/curl",
			"zoi:@core/expat",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/jsoncpp",
			"zoi:@core/libarchive",
			"zoi:@core/libuv",
			"zoi:@core/ncurses",
			"zoi:@core/rhash",
			"zoi:@core/zlib",
		},
		optional = {
			"zoi:@core/make:for the Unix Makefiles generator",
			"zoi:@core/ninja:for the Ninja generator",
		},
	},
})

local src = "cmake-" .. version

function prepare()
	-- The pinned tarball is also the one the signed list names.
	sh.run(
		[[
		grep -E "  cmake-$VER\.tar\.gz$" "cmake-$VER-SHA-256.txt" | sha256sum -c -
		rm "cmake-$VER.tar.gz"
	]],
		{ VER = version }
	)
end

function build()
	-- cmake-mode.el is installed uncompiled; Emacs compiles it when needed
	-- (Arch Linux byte-compiles it).
	sh.run(
		[[
		cd "$SRC"
		./bootstrap \
			--prefix=/usr \
			--mandir=/share/man \
			--docdir=/share/doc/cmake \
			--datadir=/share/cmake \
			--sphinx-man \
			--sphinx-html \
			--system-libs \
			--parallel="$(nproc)"
		make -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	-- The HTML manual's reStructuredText sources, as Arch Linux.
	sh.run([[rm -r "$ROOT/usr/share/doc/cmake/html/_sources"]])
	zlicense(src .. "/LICENSE.rst")
	zlicense(src .. "/Utilities/cmrapidhash/LICENSE", "LICENSE.rapidhash")
end

function test()
	-- CMake's test suite, as Rocky Linux runs it, without the tests Rocky
	-- leaves out: CTestTestUpload uploads to a server on the network, and
	-- CustomCommand and RunCMake.PositionIndependentCode fail when the
	-- build's flags add hardening (PIE and the like) to the test projects.
	-- RunCMake.ParseImplicitLinkInfo parses recorded output of compilers and
	-- fails where a static libgfortran and libquadmath are installed, as here.
	-- RunCMake.find_package needs an empty directory that Zoi's source bundle drops.
	-- The CPack RPM tests need rpmbuild, which is not here, and skip
	-- themselves. Then the staged cmake configures and builds a project.
	sh.run(
		[[
		cd "$SRC"
		mkdir -p Tests/RunCMake/find_package/FindRootPathAndPrefixPathAreEqual/emptydir
		bin/ctest -j"$(nproc)" --output-on-failure \
			-E 'CTestTestUpload|CustomCommand|RunCMake\.PositionIndependentCode|RunCMake\.ParseImplicitLinkInfo'
	]],
		{ SRC = src }
	)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		cmake="$ROOT/usr/bin/cmake"
		"$cmake" --version | grep -F "$VER"
		test -f "$ROOT/usr/share/man/man1/cmake.1"
		w="$(mktemp -d "$PWD/cmake-test.XXXXXX")"
		mkdir "$w/src"
		cat > "$w/src/CMakeLists.txt" <<'CM'
cmake_minimum_required(VERSION 3.20)
project(hello C)
add_executable(hello hello.c)
CM
		printf '#include <stdio.h>\nint main(void) { puts("hello from cmake"); return 0; }\n' > "$w/src/hello.c"
		"$cmake" -S "$w/src" -B "$w/build" -G "Unix Makefiles"
		"$cmake" --build "$w/build"
		test "$("$w/build/hello")" = "hello from cmake"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
