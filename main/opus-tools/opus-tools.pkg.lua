local version = ZOI.VERSION or "0.2"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD,
-- Gentoo's Manifest and Fedora's sources file (sha512). Upstream publishes
-- no signature.
local sha512 =
	"6fdde8d938e8fadc9391b5d188883dab0aecf8b27d40d00b5d67d8fac9cfd9d5107b1934bfe6310587400f277c99d1db5cabf3d26f340ce2141873dec238e5ce"

-- Xiph.Org's command-line Opus tools, as Arch Linux builds them: opusenc
-- (WAV, AIFF, FLAC and raw input, through @main/libopusenc), opusdec
-- (through @main/opusfile), opusinfo and opusrtp, which captures RTP
-- streams with libpcap (core/libpcap; Arch Linux's build does not find
-- it). Kdenlive and audiocd-kio (@main/kde/audiocd-kio) run opusenc to
-- write Opus files. With their manual pages.

metadata({
	name = "opus-tools",
	repo = "main",
	version = version,
	revision = "1",
	description = "Command-line tools to encode, decode, inspect and stream Opus audio",
	website = "https://opus-codec.org/",
	git = "https://gitlab.xiph.org/xiph/opus-tools",
	license = "BSD-2-Clause AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Xiph.Org Foundation",
		website = "https://opus-codec.org/",
	},
	bins = { "opusdec", "opusenc", "opusinfo", "opusrtp" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/bin/opusenc" },
		hints = { dnf = "opus-tools", pacman = "opus-tools", apt = "opus-tools" },
	},
	tags = { "c", "cli", "audio", "opus", "encoder" },
	sources = {
		{
			url = "https://downloads.xiph.org/releases/opus/opus-tools-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/flac:dev",
					"zoi:@core/gcc",
					"zoi:@core/libogg:dev",
					"zoi:@core/libpcap",
					"zoi:@core/make",
					"zoi:@core/opus:dev",
					"zoi:@core/pkgconf",
					"zoi:@main/libopusenc:dev",
					"zoi:@main/opusfile:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/flac:libs",
			"zoi:@core/glibc",
			"zoi:@core/libogg",
			"zoi:@core/libpcap",
			"zoi:@core/opus",
			"zoi:@main/libopusenc",
			"zoi:@main/opusfile",
		},
	},
	test = {
		required = {
			-- writes the test WAV
			"zoi:@core/python",
		},
	},
})

local src = "opus-tools-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Two seconds of a 48 kHz stereo tone (WAV) through opusenc, opusinfo
	-- and opusdec, and opusrtp is built with libpcap.
	sh.run([[
		w="$(mktemp -d "$PWD/opus-tools-test.XXXXXX")"
		python3 -c '
import math, struct, wave, sys
with wave.open(sys.argv[1], "wb") as f:
    f.setnchannels(2)
    f.setsampwidth(2)
    f.setframerate(48000)
    f.writeframes(b"".join(struct.pack("<hh", int(9000 * math.sin(i / 20)), int(9000 * math.sin(i / 30))) for i in range(96000)))
' "$w/in.wav"
		"$ROOT/usr/bin/opusenc" --quiet --bitrate 64 --title Zoi "$w/in.wav" "$w/out.opus"
		"$ROOT/usr/bin/opusinfo" "$w/out.opus" | grep -q 'title=Zoi'
		"$ROOT/usr/bin/opusdec" --quiet "$w/out.opus" "$w/back.wav"
		test "$(stat -c %s "$w/back.wav")" -gt 300000
		readelf -d "$ROOT/usr/bin/opusrtp" | grep -q 'NEEDED.*\[libpcap\.so'
		test -f "$ROOT/usr/share/man/man1/opusenc.1"
		rm -rf "$w"
	]])
	return true
end
