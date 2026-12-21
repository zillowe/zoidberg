local version = ZOI.VERSION or "2.3.0"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- KDE's release tarball. No distribution publishes a SHA512 for 2.3.0, so
-- the hash is Arch Linux's sha256sums, which matches the checksum file
-- download.kde.org serves for it. Arch Linux also checks its signature, by
-- Laurent Montel (90A774939A973FF1ECC827788FFE4352ED54BB8A), whose key
-- expired on 2026-11-25 (in KDE's release keyring; the keyservers do not
-- carry it): Sequoia's policy accepts no signing key of it
-- today, so the hash is pinned without the signature check. Later releases
-- are signed with his newer key, 1EB764767FF749BD1D148339CC6BAD6449CA67C2.
local sha256 = "dba60c5872e6b3197b4e3427ca952e9af7d0717ff6503ac52c2a7562ff62bc34"
-- The license texts upstream ships in LICENSES/.
local licenses = {
	"BSD-3-Clause",
	"CC-BY-SA-4.0",
	"CC0-1.0",
	"GPL-2.0-or-later",
	"LGPL-2.0-only",
	"LGPL-2.0-or-later",
	"LGPL-2.1-or-later",
	"MIT",
}

-- Text addons for KDE PIM and others (auto-correction, emoticons, grammar
-- checking, translation, text-to-speech and the AI text generation plugins,
-- with the Qt Designer plugin), as Arch Linux builds it, with Vosk
-- speech-to-text on the system's libvosk (@main/vosk-api), through Arch
-- Linux's system-vosk patch (patches/; speech models are downloaded by the
-- plugin at run time). The grammar checkers it talks to at run time are
-- optional, as Arch Linux's optdepends: a local LanguageTool server
-- (@extra/languagetool, languagetool.service; LanguageTool's online
-- service works without it) and Grammalecte (@main/grammalecte) for
-- French.
-- Upstream's tests run in test() (Arch Linux does not run them).
--   main: the libraries, programs, plugins and data
--   dev:  headers, .so links and CMake packages

metadata({
	name = "ktextaddons",
	repo = "main/kde",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Various text handling addons",
	website = "https://invent.kde.org/libraries/ktextaddons",
	git = "https://invent.kde.org/libraries/ktextaddons",
	license = "BSD-3-Clause AND CC-BY-SA-4.0 AND CC0-1.0 AND GPL-2.0-or-later AND LGPL-2.0-only AND LGPL-2.0-or-later AND LGPL-2.1-or-later AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The KDE Community",
		website = "https://kde.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "kokoro_helper.py", "whisper_helper.py" },
		dev = {},
	},
	sub_provides = {
		main = {
			"libKF6TextAddonsWidgets.so",
			"libKF6TextAutoCorrectionCore.so",
			"libKF6TextAutoCorrectionWidgets.so",
			"libKF6TextAutoGenerateText.so",
			"libKF6TextAutoGenerateTextMcpProtocolCore.so",
			"libKF6TextAutoGenerateTextMcpProtocolWidgets.so",
			"libKF6TextCustomEditor.so",
			"libKF6TextEditTextToSpeech.so",
			"libKF6TextEmoticonsCore.so",
			"libKF6TextEmoticonsWidgets.so",
			"libKF6TextGrammarCheck.so",
			"libKF6TextSpeechToText.so",
			"libKF6TextTranslator.so",
			"libKF6TextUtils.so",
			"libkokoroinstalltexttospeech.so",
			"libkokorotexttospeech.so",
			"libmcpprotocolclientplugin.so",
			"libmcpprotocolserverplugin.so",
			"libspeechtotextwhisper.so",
			"libspeechtotextwhisperinstall.so",
			"libtextautogenerategenericnetwork.so",
			"libtextautogeneratellamacpp.so",
			"libtextautogeneratelmstudio.so",
			"libtextautogenerateollama.so",
			"libtextautogenerateollamacloud.so",
			"libtextautogenerateollamacommon.so",
			"libtextautogenerateollamaonline.so",
			"libtextautogenerateplugincommon.so",
			"libtextutils-cmark-rc-copy.so",
		},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libKF6TextEmoticonsCore.so.1" },
			hints = { dnf = "ktextaddons", pacman = "ktextaddons" },
		},
	},
	tags = { "kde", "qt6", "text", "editor", "translation", "library" },
	sources = {
		{
			url = "https://download.kde.org/stable/ktextaddons/ktextaddons-" .. version .. ".tar.xz",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@main/kde/extra-cmake-modules",
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-speech:dev",
					"zoi:@main/kde/qt6-tools:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
					"zoi:@main/vosk-api",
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
					"zoi:@main/kde/karchive",
					"zoi:@main/kde/kcolorscheme",
					"zoi:@main/kde/kconfig",
					"zoi:@main/kde/kcoreaddons",
					"zoi:@main/kde/ki18n",
					"zoi:@main/kde/kiconthemes",
					"zoi:@main/kde/kio",
					"zoi:@main/kde/kitemviews",
					"zoi:@main/kde/kservice",
					"zoi:@main/kde/ktextwidgets",
					"zoi:@main/kde/kwidgetsaddons",
					"zoi:@main/kde/qt6-base",
					"zoi:@main/kde/qt6-multimedia",
					"zoi:@main/kde/qt6-speech",
					"zoi:@main/kde/qtkeychain-qt6",
					"zoi:@main/kde/sonnet",
					"zoi:@main/kde/syntax-highlighting",
					"zoi:@main/vosk-api",
				},
				optional = {
					"zoi:@extra/languagetool: local LanguageTool grammar checking",
					"zoi:@main/grammalecte: French grammar checking",
				},
			},
			dev = {
				required = {
					"zoi:@main/kde/karchive:dev",
					"zoi:@main/kde/kcolorscheme:dev",
					"zoi:@main/kde/kconfig:dev",
					"zoi:@main/kde/kcoreaddons:dev",
					"zoi:@main/kde/ki18n:dev",
					"zoi:@main/kde/kiconthemes:dev",
					"zoi:@main/kde/kio:dev",
					"zoi:@main/kde/kitemviews:dev",
					"zoi:@main/kde/kservice:dev",
					"zoi:@main/kde/ktextaddons",
					"zoi:@main/kde/ktextwidgets:dev",
					"zoi:@main/kde/kwidgetsaddons:dev",
					"zoi:@main/kde/qt6-base:dev",
					"zoi:@main/kde/qt6-multimedia:dev",
					"zoi:@main/kde/qt6-speech:dev",
					"zoi:@main/kde/qtkeychain-qt6:dev",
					"zoi:@main/kde/sonnet:dev",
					"zoi:@main/kde/syntax-highlighting:dev",
				},
			},
		},
	},
})

local src = "ktextaddons-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libKF6TextAddonsWidgets.so",
	"usr/lib/libKF6TextAutoCorrectionCore.so",
	"usr/lib/libKF6TextAutoCorrectionWidgets.so",
	"usr/lib/libKF6TextAutoGenerateText.so",
	"usr/lib/libKF6TextAutoGenerateTextMcpProtocolCore.so",
	"usr/lib/libKF6TextAutoGenerateTextMcpProtocolWidgets.so",
	"usr/lib/libKF6TextCustomEditor.so",
	"usr/lib/libKF6TextEditTextToSpeech.so",
	"usr/lib/libKF6TextEmoticonsCore.so",
	"usr/lib/libKF6TextEmoticonsWidgets.so",
	"usr/lib/libKF6TextGrammarCheck.so",
	"usr/lib/libKF6TextSpeechToText.so",
	"usr/lib/libKF6TextTranslator.so",
	"usr/lib/libKF6TextUtils.so",
	"usr/lib/libtextutils-cmark-rc-copy.so",
}

function build()
	once.run("built", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-system-vosk.patch"]], { SRC = src })
		cmake.configure(src, "build", {
			"-DBUILD_TESTING=ON",
			"-DBUILD_DESIGNERPLUGIN=ON",
			-- As Arch Linux: Vosk speech-to-text on the system's libvosk.
			"-DSPEAK_TO_TEXT_VOSK_PLUGIN=ON",
			"-DUSE_SYSTEM_VOSK=ON",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			# Upstream's tests, as Alpine Linux runs them, without the grammar
			# checker, translator and go-to-line widget tests, on Qt's
			# offscreen platform with a private home and runtime directory.
			export QT_QPA_PLATFORM=offscreen HOME="$PWD/test-home" XDG_RUNTIME_DIR="$PWD/test-run"
			rm -rf "$HOME" "$XDG_RUNTIME_DIR" && mkdir -p "$HOME" && mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			# The Akonadi tests against a private MariaDB or PostgreSQL server
			# are left out (those servers are not build dependencies).
			ctest --test-dir build --output-on-failure -j"$(nproc)" -E '(languagetoolconfigwidget|grammalecte(resultwidget|resultjob|configwidget)|translator-translator(widget|engineloader)|textgotolinewidget)test|akonadi-(mysql|pgsql)-'
			# The staged files.
			test -e "$ROOT/usr/lib/libKF6TextAddonsWidgets.so.1"
			test -e "$ROOT/usr/lib/libKF6TextAutoCorrectionCore.so.1"
			test -e "$ROOT/usr/lib/libKF6TextAutoCorrectionWidgets.so.1"
			test -e "$ROOT/usr/lib/libKF6TextAutoGenerateText.so.1"
			test -e "$ROOT/usr/lib/libKF6TextAutoGenerateTextMcpProtocolCore.so.1"
			test -e "$ROOT/usr/lib/libKF6TextAutoGenerateTextMcpProtocolWidgets.so.1"
			test -e "$ROOT/usr/lib/libKF6TextCustomEditor.so.1"
			test -e "$ROOT/usr/lib/libKF6TextEditTextToSpeech.so.1"
			test -e "$ROOT/usr/lib/libKF6TextEmoticonsCore.so.1"
			test -e "$ROOT/usr/lib/libKF6TextEmoticonsWidgets.so.1"
			test -e "$ROOT/usr/lib/libKF6TextGrammarCheck.so.1"
			test -e "$ROOT/usr/lib/libKF6TextSpeechToText.so.1"
			test -e "$ROOT/usr/lib/libKF6TextTranslator.so.1"
			test -e "$ROOT/usr/lib/libKF6TextUtils.so.1"
			test -e "$ROOT/usr/lib/libkokoroinstalltexttospeech.so.1"
			test -e "$ROOT/usr/lib/libkokorotexttospeech.so.1"
			test -e "$ROOT/usr/lib/libmcpprotocolclientplugin.so.0"
			test -e "$ROOT/usr/lib/libmcpprotocolserverplugin.so.0"
			test -e "$ROOT/usr/lib/libspeechtotextwhisper.so.1"
			test -e "$ROOT/usr/lib/libspeechtotextwhisperinstall.so.1"
			test -e "$ROOT/usr/lib/libtextautogenerategenericnetwork.so.1"
			test -e "$ROOT/usr/lib/libtextautogeneratellamacpp.so.1"
			test -e "$ROOT/usr/lib/libtextautogeneratelmstudio.so.1"
			test -e "$ROOT/usr/lib/libtextautogenerateollama.so.1"
			test -e "$ROOT/usr/lib/libtextautogenerateollamacloud.so.1"
			test -e "$ROOT/usr/lib/libtextautogenerateollamacommon.so.1"
			test -e "$ROOT/usr/lib/libtextautogenerateollamaonline.so.1"
			test -e "$ROOT/usr/lib/libtextautogenerateplugincommon.so.1"
			test -e "$ROOT/usr/lib/libtextutils-cmark-rc-copy.so.0"
			readelf -d "$ROOT/usr/lib/libKF6TextEmoticonsCore.so.1" | grep -q 'libQt6Core\.so\.6'
			test -x "$ROOT/usr/bin/kokoro_helper.py"
			test -x "$ROOT/usr/bin/whisper_helper.py"
			test -f "$ROOT/usr/lib/qt6/plugins/designer/textcustomeditor.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/speechtotext/speechtotext_whisper.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/speechtotext/speechtotext_vosk.so"
			readelf -d "$ROOT"/usr/lib/libvoskspeechtotext.so.* | grep -q 'libvosk\.so'
			test ! -e "$ROOT/usr/lib/libvosk.so"
			test -f "$ROOT/usr/lib/qt6/plugins/kf6/textautogeneratetext/autogeneratetext_genericnetwork.so"
			test ! -e "$ROOT/usr/include"
			test ! -e "$ROOT/usr/lib/libKF6TextAddonsWidgets.so"
		]],
		dev = [[
			test -f "$ROOT/usr/include/KF6/TextAddonsWidgets/textaddonswidgets/completionlineedit.h"
			test -f "$ROOT/usr/lib/cmake/KF6TextAddonsWidgets/KF6TextAddonsWidgetsConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KF6TextAutoCorrectionCore/KF6TextAutoCorrectionCoreConfig.cmake"
			test -f "$ROOT/usr/lib/cmake/KF6TextAutoCorrectionWidgets/KF6TextAutoCorrectionWidgetsConfig.cmake"
			grep -q "$VER" "$ROOT/usr/lib/cmake/KF6TextAddonsWidgets/KF6TextAddonsWidgetsConfigVersion.cmake"
			test -L "$ROOT/usr/lib/libKF6TextAddonsWidgets.so"
			test -L "$ROOT/usr/lib/libKF6TextAutoCorrectionCore.so"
			test -L "$ROOT/usr/lib/libKF6TextAutoCorrectionWidgets.so"
			test -L "$ROOT/usr/lib/libKF6TextAutoGenerateText.so"
			test -L "$ROOT/usr/lib/libKF6TextAutoGenerateTextMcpProtocolCore.so"
			test -L "$ROOT/usr/lib/libKF6TextAutoGenerateTextMcpProtocolWidgets.so"
			test -L "$ROOT/usr/lib/libKF6TextCustomEditor.so"
			test -L "$ROOT/usr/lib/libKF6TextEditTextToSpeech.so"
			test -L "$ROOT/usr/lib/libKF6TextEmoticonsCore.so"
			test -L "$ROOT/usr/lib/libKF6TextEmoticonsWidgets.so"
			test -L "$ROOT/usr/lib/libKF6TextGrammarCheck.so"
			test -L "$ROOT/usr/lib/libKF6TextSpeechToText.so"
			test -L "$ROOT/usr/lib/libKF6TextTranslator.so"
			test -L "$ROOT/usr/lib/libKF6TextUtils.so"
			test -L "$ROOT/usr/lib/libtextutils-cmark-rc-copy.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
