local version = ZOI.VERSION or "4.5.1"
-- Upstream signs a SHA-256 list of the release files rather than each file;
-- the recipe checks that signature, the tarball against the list, and this
-- hash.
local sha512 = "f1c1eeece7cad3ac92632460528a0d2fb53e3a4cc2c06dfabe9e237c5e337db637463a3418567f4b0a31278f7a65c3a5f0904e2e181a2b3477205444f59e6ee0"
-- Release signing key (Brad King), CMake's release manager; listed as a
-- valid key by Arch Linux.
local signing_key = "CBA23971357C2E6590D9EFD3EC8FEF3A7BFB4EDA"

metadata({
	name = "cmake",
	repo = "core",
	version = version,
	revision = "1",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local sums = "cmake-" .. version .. "-SHA-256.txt"
	cmd(
		[[
		base="https://github.com/Kitware/CMake/releases/download/v$VER"
		for f in "cmake-$VER.tar.gz" "cmake-$VER-SHA-256.txt" "cmake-$VER-SHA-256.txt.asc"; do
			curl -sSfL --retry 3 --retry-all-errors "$base/$f" -o "$f"
		done
		echo "$SHA512  cmake-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(sums, sums .. ".asc", key) then
		error("bad upstream signature on " .. sums)
	end
	cmd(
		[[
		grep -E "  cmake-$VER\.tar\.gz$" "cmake-$VER-SHA-256.txt" | sha256sum -c -
		tar -xf "cmake-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- With the system's libraries and Sphinx-built manuals, as Arch Linux
	-- builds it, without the Qt GUI (cmake-gui). cmake-mode.el is installed
	-- uncompiled; Emacs compiles it when needed.
	cmd(
		[[
		cd "cmake-$VER"
		./bootstrap \
			--prefix=/usr \
			--mandir=/share/man \
			--docdir=/share/doc/cmake \
			--datadir=/share/cmake \
			--sphinx-man \
			--sphinx-html \
			--system-libs \
			--parallel="$(nproc)"
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "cmake-$VER"
		make DESTDIR="$ROOT" install
		rm -rf "$ROOT/usr/share/doc/cmake/html/_sources"
	]],
		opts
	)
	zlicense("cmake-" .. version .. "/LICENSE.rst")
	zlicense("cmake-" .. version .. "/Utilities/cmrapidhash/LICENSE", "LICENSE.rapidhash")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cmake" --version | grep -F "$VER"
		test -f "$ROOT/usr/share/man/man1/cmake.1"
	]],
		opts
	)
	return true
end
