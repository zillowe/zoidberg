local version = ZOI.VERSION or "1.52.0"
-- Upstream attaches no source tarball to its 1.52.0 release and does not
-- sign releases, so GitHub's archive of the release tag is used, pinned by
-- hash (computed from the download; its sha256 matches Void Linux's).
local sha512 = "28793503f2be00505c3fe1dada8197a4e2d3af0d143e31ef883130fe2685d048ae9dee8efab637cdbe972461d95e210d2277b8e8fed4ae580d0cca8b505b0662"

metadata({
	name = "espeak-ng",
	repo = "core",
	version = version,
	revision = "1",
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
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pcaudiolib",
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
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "espeak-ng-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-do-not-fetch-sonic.patch"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD, except that the man pages
	-- (generated with ronn, ruby-ronn-ng, not in Zoidberg) are left out.
	-- Audio goes through pcaudiolib, speech faster than 450 words a minute
	-- through libsonic (the system's; the patch keeps the build from
	-- fetching its own).
	cmd(
		[[
		cmake -B build -S "espeak-ng-$VER" -G Ninja \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_BUILD_TYPE=None \
			-DFETCHCONTENT_FULLY_DISCONNECTED=ON \
			-DBUILD_SHARED_LIBS=ON \
			-DESPEAK_COMPAT=ON \
			-DESPEAK_BUILD_MANPAGES=OFF \
			-DUSE_LIBSONIC=ON \
			-DUSE_LIBPCAUDIO=ON \
			-DUSE_MBROLA=OFF \
			-Wno-dev
		cmake --build build -j"$(nproc)"
		# pcaudiolib must have been found: without it espeak-ng cannot speak.
		grep -q '^USE_LIBPCAUDIO:BOOL=ON' build/CMakeCache.txt
		grep -q '^PCAUDIO_LIB:FILEPATH=/' build/CMakeCache.txt
		# And the system's libsonic.
		grep -q '^SONIC_LIB:FILEPATH=/' build/CMakeCache.txt
	]],
		opts
	)
end

function package()
	-- As Arch Linux: the espeak compatibility names (espeak, speak) are
	-- installed, the old espeak headers are not.
	cmd(
		[[
		DESTDIR="$ROOT" cmake --install build
		rm -rv "$ROOT/usr/include/espeak"
	]],
		opts
	)

	local src = "espeak-ng-" .. version
	zdoc(src .. "/README.md")
	zdoc(src .. "/ChangeLog.md")
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.UCD")
end

function test()
	-- Upstream's test suite (as Arch Linux's check()), then the staged
	-- program speaks (to a WAV file) with its staged data.
	cmd(
		[[
		ctest --test-dir build --output-on-failure
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		export ESPEAK_DATA_PATH="$ROOT/usr/share"
		"$ROOT/usr/bin/espeak-ng" --version | grep -F "$VER"
		"$ROOT/usr/bin/espeak-ng" -v en -w "$PWD/espeak-test.wav" "Zoi test"
		test -s espeak-test.wav
		rm espeak-test.wav
	]],
		opts
	)
	return true
end
