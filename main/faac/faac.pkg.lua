local version = ZOI.VERSION or "2.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the faac-2.1 tag (Arch Linux's version, which it
-- builds from git); the hash matches Homebrew's faac 2.1 formula (SHA256,
-- homebrew-core commit cc29ddd08c62). Upstream signs nothing.
local sha256 = "1d4b890c7d767361987d80afdacdd654d23a748b4a273d743c174c2d57e9bce5"

-- FAAC, the AAC encoder library and command-line encoder, as Arch Linux
-- builds it (Meson, shared). Licence: since 2.0 every file is LGPL-2.1+
-- (the ISO MPEG-4 reference code and its restrictive notice, which kept
-- 1.x out of some distributions, are gone), so it is free software; AAC
-- may still be covered by patents in some countries, as with the other AAC
-- codecs (fdk-aac, ffmpeg's encoder). gst-plugins-bad's faac element uses it.
--   main: libfaac.so.1 and faac
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "faac",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Freeware Advanced Audio Coder",
	website = "https://github.com/FreewareAdvancedAudio/faac",
	git = "https://github.com/FreewareAdvancedAudio/faac",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Menno Bakker, Krzysztof Nikiel, Fabian Greffrath and the FAAC contributors",
		website = "https://github.com/FreewareAdvancedAudio/faac",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "faac" },
		dev = {},
	},
	sub_provides = {
		main = { "libfaac.so" },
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
			libs = { "libfaac.so.1" },
			hints = { pacman = "faac" },
		},
	},
	tags = { "c", "library", "audio", "codec", "aac", "encoder" },
	sources = {
		{
			url = "https://github.com/knik0/faac/archive/refs/tags/faac-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/faac",
				},
			},
		},
	},
})

local src = "faac-faac-" .. version
local dev_files = { "usr/include", "usr/lib/libfaac.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddefault_library=shared" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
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
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- encoder turns a generated WAV file into ADTS AAC.
		main = [[
			meson test -C build --print-errorlogs
			python3 - <<'EOF2'
import math, struct, wave
with wave.open("t.wav", "wb") as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(44100)
    w.writeframes(b"".join(struct.pack("<hh", int(9000 * math.sin(i / 7)), 0) for i in range(44100)))
EOF2
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/faac" -o t.aac t.wav
			head -c 2 t.aac | od -An -tx1 | grep -q 'ff f'
			rm t.wav t.aac
		]],
		dev = [[
			test -f "$ROOT/usr/include/faac.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" faac
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
