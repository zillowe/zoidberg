local version = ZOI.VERSION or "4.5.1"
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- The same release and pins as @core/cmake: upstream signs a SHA-256 list
-- of the release files rather than each file; the recipe checks that
-- signature, the tarball against the list, and both pinned hashes.
local sha512 = "f1c1eeece7cad3ac92632460528a0d2fb53e3a4cc2c06dfabe9e237c5e337db637463a3418567f4b0a31278f7a65c3a5f0904e2e181a2b3477205444f59e6ee0"
-- The signed SHA-256 list of this release.
local sums_sha512 = "40794f910ded0a5e615ca61e42e052a13036b8751e91da2922b78f4f9bd48370848aaeb74b13c8239acb2003fd06ef352a5765941465a9ea0e0cd9cfecfa407c"
-- Release signing key (Brad King), CMake's release manager; listed as a
-- valid key by Arch Linux.
local signing_key = "CBA23971357C2E6590D9EFD3EC8FEF3A7BFB4EDA"

-- cmake-gui, CMake's Qt 6 interface, which Arch Linux builds into its cmake
-- package (--qt-gui). Here it is its own recipe, as Fedora's cmake-gui:
-- qt6-base builds with CMake, so a Qt-built @core/cmake would be a build
-- cycle. CMake is bootstrapped exactly as @core/cmake does, plus --qt-gui,
-- and only the GUI's files are kept: the program, its desktop entry, MIME
-- type, icons and manual page. Version and hashes must follow @core/cmake.

metadata({
	name = "cmake-gui",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt-based user interface for CMake",
	title = "CMake",
	long_description = [[
This is the graphical interface of CMake, which prepares software for building from its source code.

- Chooses the folders of the source code and of the build
- Lists the options of the project, to search and change them
- Generates the files that Ninja, Make and other tools build from

`cmake` does the same on the command line.
]],
	screenshots = {
		{ url = "https://gitlab.kitware.com/cmake/cmake/-/raw/v" .. version .. "/Help/guide/user-interaction/GUI-Source-Binary.png", caption = "Choosing the source and build folders" },
		{ url = "https://gitlab.kitware.com/cmake/cmake/-/raw/v" .. version .. "/Help/guide/user-interaction/GUI-Configure-Dialog.png", caption = "Choosing the generator" },
	},
	categories = { "develop" },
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
	bins = { "cmake-gui" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cmake-gui" },
		hints = { dnf = "cmake-gui", pacman = "cmake" },
	},
	tags = { "cpp", "build-tool", "cmake", "qt", "qt6", "gui" },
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
					"zoi:@core/nlohmann-json",
					"zoi:@core/python/sphinx",
					"zoi:@core/rhash",
					"zoi:@core/zlib",
					"zoi:@main/kde/qt6/base:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			-- the cmake it drives, of the same release
			"zoi:@core/cmake",
			"zoi:@core/cppdap",
			"zoi:@core/curl",
			"zoi:@core/expat",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/jsoncpp",
			"zoi:@core/libarchive",
			"zoi:@core/libuv",
			"zoi:@core/rhash",
			"zoi:@core/zlib",
			"zoi:@main/kde/qt6/base",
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
	-- @core/cmake's bootstrap with Arch Linux's --qt-gui; the HTML manual
	-- belongs to @core/cmake and is not built.
	sh.run(
		[[
		cd "$SRC"
		./bootstrap \
			--prefix=/usr \
			--mandir=/share/man \
			--docdir=/share/doc/cmake \
			--datadir=/share/cmake \
			--sphinx-man \
			--system-libs \
			--qt-gui \
			--parallel="$(nproc)"
		make -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	files.keep({
		"usr/bin/cmake-gui",
		"usr/share/applications/cmake-gui.desktop",
		"usr/share/mime/packages/cmakecache.xml",
		"usr/share/icons/hicolor/*/apps/CMakeSetup.png",
		"usr/share/man/man1/cmake-gui.1",
	})
	zlicense(src .. "/LICENSE.rst")
	zlicense(src .. "/Utilities/cmrapidhash/LICENSE", "LICENSE.rapidhash")
end

function test()
	-- The staged cmake-gui starts on Qt's offscreen platform, links Qt 6,
	-- and its desktop entry and MIME type are in place. CMake itself is
	-- tested by @core/cmake.
	sh.run(
		[[
		g="$ROOT/usr/bin/cmake-gui"
		QT_QPA_PLATFORM=offscreen "$g" --version | grep -F "$VER"
		readelf -d "$g" | grep -q 'libQt6Widgets'
		grep -q '^Exec=cmake-gui' "$ROOT/usr/share/applications/cmake-gui.desktop"
		grep -q 'application/x-cmakecache' "$ROOT/usr/share/mime/packages/cmakecache.xml"
		test -f "$ROOT/usr/share/man/man1/cmake-gui.1"
		test ! -e "$ROOT/usr/bin/cmake"
	]],
		{ VER = version }
	)
	return true
end
