local version = ZOI.VERSION or "1.19.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- The same release and pin as @core/doxygen: Doxygen releases are not
-- signed; the hash matches Gentoo's Manifest and Alpine Linux's APKBUILD.
local sha512 =
	"8a2a13e09b40d631cdac97570bae6fb5331d7aebcbd6f98ac6df2d416c3e06e222ab501c9a289ab3e4b3bee43e531ffdb82844ba8ba0d465430defbd33e7e083"

-- doxywizard, Doxygen's Qt 6 front end for writing a Doxyfile and running
-- doxygen, which Arch Linux builds into its doxygen package
-- (build_wizard). Here it is its own recipe: a Qt-built @core/doxygen
-- would be a build cycle (qt6-base's build dependencies build their
-- documentation with doxygen). Doxygen's tree is configured with
-- build_wizard as Arch Linux does, but only the doxywizard target is built
-- (so neither libclang nor the system spdlog, fmt and SQLite are needed),
-- and only it and its manual page are installed. Version and hash must
-- follow @core/doxygen.

metadata({
	name = "doxywizard",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Qt-based GUI front end for Doxygen",
	title = "Doxywizard",
	long_description = [[
Doxywizard is the graphical interface of Doxygen, which makes documentation from the comments in source code.

- Asks for the most important settings step by step
- Shows every option with an explanation in the expert view
- Runs Doxygen and shows its messages

It saves the settings in a Doxyfile, which `doxygen` reads on the command line.
]],
	screenshots = {
		{ url = "https://raw.githubusercontent.com/doxygen/doxygen/Release_" .. (version:gsub("%.", "_")) .. "/doc/doxywizard_expert.png", caption = "Every option of Doxygen" },
	},
	categories = { "develop" },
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
	bins = { "doxywizard" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "doxywizard" },
		hints = { dnf = "doxygen-doxywizard", pacman = "doxygen" },
	},
	tags = { "cpp", "documentation", "qt", "qt6", "gui" },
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
					"zoi:@core/cmake",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/python",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/svg:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			-- the doxygen it runs, of the same release
			"zoi:@core/doxygen",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/svg",
		},
	},
})

local src = "doxygen-" .. version

function build()
	cmake.configure(src, "build", {
		"-Wno-dev",
		"-Dbuild_doc=OFF",
		"-Dbuild_wizard=ON",
		"-Duse_libclang=OFF",
	})
	sh.run([[cmake --build build -j"$(nproc)" --target doxywizard]])
end

function package()
	sh.run(
		[[
		install -Dm755 build/bin/doxywizard "$ROOT/usr/bin/doxywizard"
		install -Dm644 "$SRC/doc/doxywizard.1" "$ROOT/usr/share/man/man1/doxywizard.1"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged doxywizard links Qt 6 (Widgets, Xml; it uses nothing of
	-- Svg itself, so --as-needed leaves that out) and is of this
	-- release; it has no non-interactive mode to run (even --version opens
	-- a dialog). Doxygen itself is tested by @core/doxygen.
	sh.run(
		[[
		w="$ROOT/usr/bin/doxywizard"
		for lib in libQt6Widgets libQt6Xml; do
			readelf -d "$w" | grep -q "$lib"
		done
		grep -aqF "$VER" "$w"
		test -f "$ROOT/usr/share/man/man1/doxywizard.1"
	]],
		{ VER = version }
	)
	return true
end
