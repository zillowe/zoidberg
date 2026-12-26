local version = ZOI.VERSION or "6.12.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Qt's release tarball; the hash matches Fedora's sources file (SHA512).
-- Arch Linux builds the same release from the git tag. Qt does not sign
-- its tarballs.
local sha512 =
	"9106e9ab0414fc687df3da8eb9b65ac165a3dc037ac44ec9b8818ae872b909f1dcc59b0070d9e8c5e03702f76b113ca2cd1c59701fee4ea3b05a5eb5c70e2cde"

-- As Arch Linux builds it: QtTextToSpeech, its QML module (Qt Quick at
-- build time), the speech-dispatcher, Flite and mock engines.
-- Split as Fedora splits it, so qt6-speech itself does not pull in Flite:
--   main:  the libraries, plugins, QML modules and tools
--   dev:   headers, .so links, CMake packages, pkg-config files, mkspecs,
--          metatypes and module descriptions
--   flite: the Flite engine (with its CMake package)

metadata({
	name = "speech",
	repo = "main/kde/qt6",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Qt Speech support",
	website = "https://www.qt.io",
	git = "https://code.qt.io/qt/qtspeech",
	license = "LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Qt Company and the Qt Project",
		website = "https://www.qt.io",
	},
	sub_packages = { "main", "dev", "flite" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		flite = {},
	},
	sub_provides = {
		main = {
			"libQt6TextToSpeech.so",
		},
		dev = {},
		flite = {},
	},
	replaces = { "@main/kde/qt6-speech<=6.12.1" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libQt6TextToSpeech.so.6" },
			hints = { dnf = "qt6-qtspeech", pacman = "qt6-speech" },
		},
		flite = {
			files = { "/usr/lib/qt6/plugins/texttospeech/libqtexttospeech_flite.so" },
			hints = { dnf = "qt6-qtspeech-flite", pacman = "qt6-speech" },
		},
	},
	tags = { "qt", "qt6", "c++", "library", "speech", "tts", "accessibility" },
	sources = {
		{
			url = "https://download.qt.io/official_releases/qt/"
				.. version:match("^%d+%.%d+")
				.. "/"
				.. version
				.. "/submodules/qtspeech-everywhere-src-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/speech-dispatcher",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/declarative:dev",
					"zoi:@main/kde/qt6/multimedia:dev",
					"zoi:@main/flite:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/multimedia",
				},
				optional = {
					"zoi:@core/speech-dispatcher: speech-dispatcher TTS engine",
					"zoi:@main/kde/qt6/speech:flite: Flite TTS engine",
					"zoi:@main/kde/qt6/declarative: QML bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/multimedia:dev",
					"zoi:@main/kde/qt6/speech",
				},
			},
			flite = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@main/flite",
					"zoi:@main/kde/qt6/base",
					"zoi:@main/kde/qt6/multimedia",
					"zoi:@main/kde/qt6/speech",
				},
			},
		},
	},
})

local src = "qtspeech-everywhere-src-" .. version
local dev_files = {
	"usr/include/qt6",
	"usr/lib/cmake",
	"usr/lib/pkgconfig",
	"usr/lib/qt6/metatypes",
	"usr/lib/qt6/mkspecs",
	"usr/lib/qt6/modules",
	"usr/lib/libQt6*.so",
	"usr/lib/libQt6*.prl",
}
-- The Flite engine sub-package: the plugin and its CMake package.
local flite_files = {
	"usr/lib/qt6/plugins/texttospeech/libqtexttospeech_flite.so",
	"usr/lib/cmake/Qt6TextToSpeech/Qt6QTextToSpeechFlitePlugin*.cmake",
}

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DCMAKE_BUILD_TYPE=RelWithDebInfo",
			-- Fails the configure step if Flite is not found.
			"-DFEATURE_flite=ON",
			"-DCMAKE_MESSAGE_LOG_LEVEL=STATUS",
		})
		cmake.build("build")
	end)
end

--- Installs Qt's license texts (the module's and its bundled code's), as
--- Arch Linux does, into the sub-package's license directory.
local function licenses(sub)
	local dir = sub == "main" and "qt6-speech" or ("qt6-speech-" .. sub)
	sh.run([[install -Dm644 "$SRC"/LICENSES/* -t "$ROOT/usr/share/licenses/$DIR"]], { SRC = src, DIR = dir })
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(flite_files)
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
		files.remove({ flite_files[2] })
	elseif sub == "flite" then
		files.keep(flite_files)
	end
	licenses(sub)
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged libraries link QtCore; the plugins, QML modules and tools
		-- are in place.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libQt6TextToSpeech.so.6"
			readelf -d "$ROOT/usr/lib/libQt6TextToSpeech.so.6" | grep -q 'libQt6Core\.so\.6'
			test -f "$ROOT/usr/lib/qt6/qml/QtTextToSpeech/qmldir"
			test -f "$ROOT/usr/lib/qt6/plugins/texttospeech/libqtexttospeech_speechd.so"
			test -f "$ROOT/usr/lib/qt6/plugins/texttospeech/libqtexttospeech_mock.so"
			test ! -e "$ROOT/usr/lib/qt6/plugins/texttospeech/libqtexttospeech_flite.so"
			test ! -e "$ROOT/usr/include/qt6"
		]],
		dev = [[
			test -f "$ROOT/usr/include/qt6/QtTextToSpeech/QTextToSpeech"
			test -f "$ROOT/usr/lib/cmake/Qt6TextToSpeech/Qt6TextToSpeechConfig.cmake"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion Qt6TextToSpeech)" = "$VER"
			test ! -e "$ROOT/usr/lib/cmake/Qt6TextToSpeech/Qt6QTextToSpeechFlitePluginConfig.cmake"
		]],
		flite = [[
			f="$ROOT/usr/lib/qt6/plugins/texttospeech/libqtexttospeech_flite.so"
			readelf -d "$f" | grep -q 'libflite\.so'
			readelf -d "$f" | grep -q 'libQt6TextToSpeech'
			test -f "$ROOT/usr/lib/cmake/Qt6TextToSpeech/Qt6QTextToSpeechFlitePluginConfig.cmake"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
