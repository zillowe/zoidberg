local version = ZOI.VERSION or "2.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file and Gentoo's Manifest (SHA512). Arch Linux builds the same tag
-- from git. Upstream signs nothing.
local sha512 =
	"1ca2f4145651490ef8405fdb830a3b42e885020a7603d965f6a5581b01bed41047d396b38c2ceab138fc0b28d28078db17acd2b5a84c6444cb99d65c581afa72"

-- As Arch Linux builds it (shared libraries, ALSA audio output, the
-- 16 kHz kal voice as the default one), with every voice upstream ships,
-- as Fedora builds it (upstream's default language and voice list: the
-- English, Indic and grapheme languages and lexicons and the awb, kal,
-- kal16, rms, slt and time_awb voices; Arch Linux builds only kal16 and
-- slt). core/ffmpeg's flite filter links all six voices by name.
-- flite_time is not installed and the commands' build-tree RPATH is
-- dropped (with patchelf; Arch Linux uses chrpath, not packaged). Built
-- serially, as Arch Linux and Fedora build it (upstream's makefiles race).
-- Upstream's tests are not run (Arch Linux does not run them either):
-- test() synthesizes speech with the staged command. Qt's Flite speech
-- engine (@main/kde/qt6-speech:flite) uses it.
--   main: the libraries and the flite commands
--   dev:  the headers and the .so links

metadata({
	name = "flite",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "A lightweight speech synthesis engine",
	website = "http://www.festvox.org/flite/",
	git = "https://github.com/festvox/flite",
	license = "LicenseRef-Flite",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alan W Black, Kevin A. Lenzo and Carnegie Mellon University",
		website = "http://www.festvox.org/flite/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"flite",
			"flite_cmu_time_awb",
			"flite_cmu_us_awb",
			"flite_cmu_us_kal",
			"flite_cmu_us_kal16",
			"flite_cmu_us_rms",
			"flite_cmu_us_slt",
		},
		dev = {},
	},
	sub_provides = {
		main = {
			"libflite.so",
			"libflite_cmu_grapheme_lang.so",
			"libflite_cmu_grapheme_lex.so",
			"libflite_cmu_indic_lang.so",
			"libflite_cmu_indic_lex.so",
			"libflite_cmu_time_awb.so",
			"libflite_cmu_us_awb.so",
			"libflite_cmu_us_kal.so",
			"libflite_cmu_us_kal16.so",
			"libflite_cmu_us_rms.so",
			"libflite_cmu_us_slt.so",
			"libflite_cmulex.so",
			"libflite_usenglish.so",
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
			libs = { "libflite.so.1" },
			commands = { "flite" },
			hints = { dnf = "flite", pacman = "flite", apt = "flite" },
		},
	},
	tags = { "c", "library", "speech", "tts", "accessibility", "cli" },
	sources = {
		{
			url = "https://github.com/festvox/flite/archive/v" .. version .. "/flite-" .. version .. ".tar.gz",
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patchelf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/flite",
				},
			},
		},
	},
})

local src = "flite-" .. version
local dev_files = { "usr/include", "usr/lib/libflite*.so" }

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# flite_time is a timing demo (as Arch Linux, not installed).
			sed -i '/$(INSTALL) -m 755 $(BINDIR)\/flite_time $(DESTDIR)$(INSTALLBINDIR)/d' main/Makefile
			autoreconf -fiv
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--enable-shared",
			"--with-audio=alsa",
			"--with-vox=cmu_us_kal16",
			-- upstream's full list (config/default.lv), as Fedora
			"--with-langvox=default",
		})
		autotools.make(src, { "-j1" })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		rm -f "$ROOT"/usr/lib/libflite*.a
		# The build tree's RPATH (Arch Linux: chrpath -d).
		for f in "$ROOT"/usr/bin/*; do patchelf --remove-rpath "$f"; done
	]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged command lists the voices and speaks a sentence into a
		-- WAV file with each of them.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/flite" --version | grep -q "$VER"
			voices="$("$ROOT/usr/bin/flite" -lv)"
			for v in awb kal kal16 rms slt; do
				echo "$voices" | grep -q "$v"
				"$ROOT/usr/bin/flite" -voice "$v" -t 'Zoi speaks.' -o "flite-$v.wav"
				head -c 4 "flite-$v.wav" | grep -q 'RIFF'
				test "$(stat -c %s "flite-$v.wav")" -gt 10000
			done
			! readelf -d "$ROOT/usr/bin/flite" | grep -q 'RPATH\|RUNPATH'
			test ! -e "$ROOT/usr/bin/flite_time"
			# the limited-domain clock voice (the flite filter links it)
			test -x "$ROOT/usr/bin/flite_cmu_time_awb"
			test -e "$ROOT/usr/lib/libflite_cmu_time_awb.so.1"
			test -e "$ROOT/usr/lib/libflite_cmu_grapheme_lang.so.1"
		]],
		dev = [[
			test -f "$ROOT/usr/include/flite/flite.h"
			test -L "$ROOT/usr/lib/libflite.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
