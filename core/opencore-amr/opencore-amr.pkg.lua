local version = ZOI.VERSION or "0.1.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD and Alpine Linux's APKBUILD
-- (sha512). Upstream publishes no signature.
local sha512 =
	"8955169954b09d2d5e2190888602c75771b72455290db131ab7f40b587df32ea6a60f205126b09193b90064d0fd82b7d678032e2b4c684189788e175b83d0aa7"

-- As Arch Linux builds it: regenerated autotools, shared only,
-- --as-needed, with the example programs (amrnb-enc, amrnb-dec,
-- amrwb-dec). Split:
--   main: libopencore-amrnb.so.0, libopencore-amrwb.so.0 and the examples
--   dev:  the headers, .so links and pkg-config files
-- core/ffmpeg links it (--enable-libopencore_amrnb, --enable-libopencore_amrwb;
-- Apache-2.0, hence FFmpeg's --enable-version3).

metadata({
	name = "opencore-amr",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Adaptive Multi-Rate (AMR-NB and AMR-WB) speech codec libraries",
	website = "https://opencore-amr.sourceforge.io/",
	git = "https://git.code.sf.net/p/opencore-amr/code",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The opencore-amr contributors (from Android's OpenCORE)",
		website = "https://opencore-amr.sourceforge.io/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "amrnb-dec", "amrnb-enc", "amrwb-dec" },
		dev = {},
	},
	sub_provides = {
		main = { "libopencore-amrnb.so", "libopencore-amrwb.so" },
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
			libs = { "libopencore-amrnb.so.0", "libopencore-amrwb.so.0" },
			hints = { pacman = "opencore-amr", apt = "libopencore-amrnb0" },
		},
	},
	tags = { "c++", "library", "audio", "codec", "speech" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/sourceforge/opencore-amr/opencore-amr-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/c6/opencore-amr-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/opencore-amr",
				},
			},
		},
	},
})

local src = "opencore-amr-" .. version

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
		autotools.configure(src, { "--disable-static", "--enable-examples" })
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
		files.keep({ "usr/lib/libopencore-amr*.so.*", "usr/bin" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libopencore-amrnb.so", "usr/lib/libopencore-amrwb.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- One second of silence (16-bit, 8 kHz WAV) through amrnb-enc and
		-- back through amrnb-dec.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			w="$(mktemp -d "$PWD/amr-test.XXXXXX")"
			{
				printf 'RIFF\044\076\000\000WAVEfmt \020\000\000\000\001\000\001\000\100\037\000\000\200\076\000\000\002\000\020\000data\000\076\000\000'
				head -c 15872 /dev/zero
			} > "$w/in.wav"
			"$ROOT/usr/bin/amrnb-enc" "$w/in.wav" "$w/out.amr"
			head -c 6 "$w/out.amr" | grep -q '#!AMR'
			"$ROOT/usr/bin/amrnb-dec" "$w/out.amr" "$w/back.wav"
			test -s "$w/back.wav"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/opencore-amrnb/interf_enc.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" opencore-amrnb opencore-amrwb
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
