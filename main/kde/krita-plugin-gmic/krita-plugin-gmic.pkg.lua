local version = ZOI.VERSION or "3.7.4.1"
local cmake = REQUIRE("cmake")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball of Krita's G'MIC-Qt fork; the hash is the sha256 in
-- upstream's checksum.txt for the release (GitHub publishes the same
-- digest for the asset). Arch Linux builds the same tag from git. Upstream
-- publishes no signature.
local sha256 = "15674b544264fbc3f020be6fae27477aee6ac49316416f538e578a18ddb23879"

-- As Arch Linux's krita-plugin-gmic: G'MIC-Qt as a Krita plugin (Filter >
-- Start G'MIC-Qt), built from Krita's fork of G'MIC-Qt for Qt 6 with KF6,
-- linked against the system's G'MIC (@main/gmic) instead of the copy in
-- the tarball, which is removed first, as Arch does. Krita's own builds
-- pin the older 3.7.2.2 of this fork and bundle G'MIC; Arch's release is
-- used here. Its colour LUTs are @main/gmic's (Arch removes the copy this
-- installs); the neural network and light-leak data stay. No test suite:
-- test() checks the staged plugin and its links.

metadata({
	name = "krita-plugin-gmic",
	repo = "main/kde",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "G'MIC-Qt plugin for Krita",
	website = "https://krita.org/",
	git = "https://github.com/vanyossi/gmic",
	license = "CECILL-2.1 AND CECILL-C",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Krita developers and the G'MIC developers",
		website = "https://krita.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "krita-gmic", pacman = "krita-plugin-gmic" },
	},
	tags = { "c++", "kde", "qt", "graphics", "image-processing", "plugin" },
	sources = {
		{
			url = "https://github.com/vanyossi/gmic/releases/download/v"
				.. version
				.. "/gmic-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/fftw:dev",
					"zoi:@core/gcc",
					"zoi:@core/libpng",
					"zoi:@core/make",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/zlib",
					"zoi:@main/gmic:dev",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/krita",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-tools:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/curl",
			"zoi:@core/fftw:libs",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libgomp",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libpng",
			"zoi:@core/xorg/libx11",
			"zoi:@core/zlib",
			"zoi:@main/gmic",
			"zoi:@main/kde/kcoreaddons",
			"zoi:@main/kde/krita",
			"zoi:@main/kde/qt6-base",
		},
	},
})

local src = "gmic-v" .. version

function prepare()
	-- As Arch Linux: the bundled G'MIC goes, so the system's is used.
	sh.run([[rm -r "$SRC/src"]], { SRC = src })
end

function build()
	once.run("built", function()
		-- Not cmake.configure(): upstream refuses the build type None. Release
		-- is its default, which Arch Linux uses. As Arch Linux also Qt's
		-- directory on PATH: configuring makes the translations with a script
		-- that looks for lrelease there, and the build fails without them.
		sh.run(
			[[
			export PATH="$PATH:/usr/lib/qt6/bin"
			cmake -S "$SRC/gmic-qt" -B build -G Ninja \
				-DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=Release \
				-DENABLE_SYSTEM_GMIC=ON \
				-DBUILD_WITH_QT6=ON \
				-DGMIC_QT_HOST=krita-plugin
			for l in translations/uk translations/filters/de; do
				test -s "$SRC/gmic-qt/$l.qm"
			done
		]],
			{ SRC = src }
		)
		cmake.build("build")
	end)
end

function package()
	cmake.install("build")
	-- @main/gmic ships the colour LUTs.
	sh.run([[rm "$ROOT/usr/share/gmic/gmic_cluts.gmz"]])
	zlicense(src .. "/COPYING")
end

function test()
	sh.run([[
		p="$ROOT/usr/lib/kritaplugins/krita_gmic_qt.so"
		test -f "$p"
		readelf -d "$p" | grep -q 'libgmic\.so\.1'
		readelf -d "$p" | grep -q 'libkritaqmicinterface'
		test -f "$ROOT/usr/share/gmic/gmic_denoise_cnn.gmz"
		test ! -e "$ROOT/usr/share/gmic/gmic_cluts.gmz"
	]])
	return true
end
