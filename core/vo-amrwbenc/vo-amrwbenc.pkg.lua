local version = ZOI.VERSION or "0.1.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD, Gentoo's Manifest and Fedora's
-- sources file (sha512). Upstream publishes no signature.
local sha512 =
	"5f132f798f00ec2c0619700ab1ce456897792b45631af4b538c866636af9c9de5600af5f79040c41c3dc69c17cf4be7032139a9518a46a4276431e091f3dd6a9"

-- VisualOn's AMR-WB encoder from Android's Stagefright (the encoder that
-- core/opencore-amr, decoders only for AMR-WB, lacks), as Fedora builds it
-- (Arch Linux does not package it): shared only, with --as-needed, and
-- with the example encoder (amrwb-enc), as core/opencore-amr ships its
-- examples. core/ffmpeg links it (--enable-libvo-amrwbenc) and
-- @main/gstreamer/gst-plugins-bad builds its voamrwbenc element on it, as Fedora
-- does. Split:
--   main: libvo-amrwbenc.so.0 and amrwb-enc
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "vo-amrwbenc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "VisualOn AMR-WB (Adaptive Multi-Rate Wideband) speech encoder library",
	website = "https://opencore-amr.sourceforge.io/",
	git = "https://git.code.sf.net/p/opencore-amr/vo-amrwbenc",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "VisualOn and the opencore-amr contributors (from Android)",
		website = "https://opencore-amr.sourceforge.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "amrwb-enc" },
		dev = {},
	},
	sub_provides = {
		main = { "libvo-amrwbenc.so" },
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
			libs = { "libvo-amrwbenc.so.0" },
			hints = { dnf = "vo-amrwbenc", apt = "libvo-amrwbenc0" },
		},
	},
	tags = { "c", "library", "audio", "codec", "speech" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/opencore-amr/vo-amrwbenc/vo-amrwbenc-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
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
					"zoi:@core/vo-amrwbenc",
				},
			},
		},
	},
})

local src = "vo-amrwbenc-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--enable-example" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/bin", "usr/lib/libvo-amrwbenc.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libvo-amrwbenc.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- One second of silence (16-bit, 16 kHz WAV) through amrwb-enc.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			w="$(mktemp -d "$PWD/amrwb-test.XXXXXX")"
			{
				printf 'RIFF\044\175\000\000WAVEfmt \020\000\000\000\001\000\001\000\200\076\000\000\000\175\000\000\002\000\020\000data\000\175\000\000'
				head -c 32000 /dev/zero
			} > "$w/in.wav"
			"$ROOT/usr/bin/amrwb-enc" "$w/in.wav" "$w/out.awb"
			head -c 9 "$w/out.awb" | grep -q '#!AMR-WB'
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/vo-amrwbenc/enc_if.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion vo-amrwbenc)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
