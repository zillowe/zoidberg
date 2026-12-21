local version = ZOI.VERSION or "1.52.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- Upstream attaches no source tarball to its 1.52.0 release and does not
-- sign releases, so GitHub's archive of the release tag is used, pinned by
-- hash (computed from the download; its sha256 matches Void Linux's).
local sha512 =
	"28793503f2be00505c3fe1dada8197a4e2d3af0d143e31ef883130fe2685d048ae9dee8efab637cdbe972461d95e210d2277b8e8fed4ae580d0cca8b505b0662"

-- As Arch Linux builds it, with its test suite and man pages, plus MBROLA
-- voices (beyond Arch, whose build finds no mbrola program and leaves them
-- out): eSpeak NG runs @core/mbrola, when installed, for its mb-* voices.
-- Rocky Linux's patch (for
-- 1.51, CVE-2023-49990 to 49994) is in 1.52.

metadata({
	name = "espeak-ng",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "Multi-lingual software speech synthesizer",
	website = "https://github.com/espeak-ng/espeak-ng",
	git = "https://github.com/espeak-ng/espeak-ng",
	-- GPL-3.0-or-later (README.md), as Arch Linux; the Unicode character
	-- data built into ucd-tools is under the Unicode license (COPYING.UCD).
	-- COPYING.BSD2 (getopt.c) and COPYING.APACHE cover Windows and Android
	-- code that is not built.
	license = "GPL-3.0-or-later AND Unicode-DFS-2016",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Reece H. Dunn, Jonathan Duddington and the eSpeak NG contributors",
		website = "https://github.com/espeak-ng/espeak-ng",
	},
	bins = { "espeak-ng", "espeak", "speak", "speak-ng" },
	provides = { "libespeak-ng.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libespeak-ng.so.1" },
		commands = { "espeak-ng" },
		hints = { dnf = "espeak-ng", pacman = "espeak-ng" },
	},
	tags = { "c", "library", "cli", "speech", "tts", "accessibility" },
	sources = {
		{
			url = "https://github.com/espeak-ng/espeak-ng/archive/refs/tags/" .. version .. ".tar.gz",
			name = "espeak-ng-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- bash, which and sha1sum (coreutils), for the test suite.
					"zoi:@core/bash",
					"zoi:@core/cmake",
					"zoi:@core/coreutils",
					"zoi:@core/gcc",
					"zoi:@core/libsonic",
					-- found at configure time, or the mb-* voices and phoneme
					-- tables are not installed (and the mbrola test, which
					-- skips the voices that are not installed, not run)
					"zoi:@core/mbrola",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pcaudiolib",
					-- the man pages
					"zoi:@core/ruby/ronn-ng",
					"zoi:@core/which",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/libsonic",
			"zoi:@core/pcaudiolib",
		},
		optional = {
			"zoi:@extra/mbrola-voices: the MBROLA voice databases for the mb-* voices",
			"zoi:@core/mbrola: the mb-* voices (with MBROLA voice data in /usr/share/mbrola)",
		},
	},
})

local src = "espeak-ng-" .. version

function prepare()
	sh.run([[cd "$SRC" && patch -Np1 -i "$PKGLUADIR/patches/0001-do-not-fetch-sonic.patch"]], { SRC = src })
end

function build()
	-- Arch Linux's options (the man pages generated with ronn), and MBROLA
	-- (run as a program, so nothing is linked). Audio goes through
	-- pcaudiolib, speech faster than 450 words a minute through libsonic
	-- (the system's; the patch keeps the build from fetching its own).
	cmake.configure(src, "build", {
		"-DFETCHCONTENT_FULLY_DISCONNECTED=ON",
		"-DBUILD_SHARED_LIBS=ON",
		"-DESPEAK_COMPAT=ON",
		"-DESPEAK_BUILD_MANPAGES=ON",
		"-DUSE_LIBSONIC=ON",
		"-DUSE_LIBPCAUDIO=ON",
		"-DUSE_MBROLA=ON",
		"-Wno-dev",
	})
	cmake.build("build")
	-- pcaudiolib must have been found (without it espeak-ng cannot speak),
	-- and the system's libsonic.
	sh.run([[
		grep -q '^USE_LIBPCAUDIO:BOOL=ON' build/CMakeCache.txt
		grep -q '^USE_MBROLA:BOOL=ON' build/CMakeCache.txt
		grep -q '^PCAUDIO_LIB:FILEPATH=/' build/CMakeCache.txt
		grep -q '^SONIC_LIB:FILEPATH=/' build/CMakeCache.txt
	]])
end

function package()
	-- As Arch Linux: the espeak compatibility names (espeak, speak) are
	-- installed, the old espeak headers are not.
	cmake.install("build")
	sh.run([[rm -r "$ROOT/usr/include/espeak"]])
	zdoc(src .. "/README.md")
	zdoc(src .. "/ChangeLog.md")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.UCD")
end

function test()
	-- Upstream's test suite (as Arch Linux's check()), then the staged
	-- program speaks (to a WAV file) with its staged data.
	cmake.test("build")
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		export ESPEAK_DATA_PATH="$ROOT/usr/share"
		"$ROOT/usr/bin/espeak-ng" --version | grep -F "$VER"
		test -s "$ROOT/usr/share/man/man1/espeak-ng.1"
		test -s "$ROOT/usr/share/man/man1/speak-ng.1"
		# The mb-* voice definitions and phoneme tables are installed.
		test -n "$(ls "$ROOT"/usr/share/espeak-ng-data/voices/mb/)"
		test -n "$(ls "$ROOT"/usr/share/espeak-ng-data/mbrola_ph/)"
		"$ROOT/usr/bin/espeak-ng" -v en -w "$PWD/espeak-test.wav" "Zoi test"
		head -c 4 espeak-test.wav | grep -q RIFF
		rm espeak-test.wav
	]],
		{ VER = version }
	)
	return true
end
