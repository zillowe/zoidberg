local version = ZOI.VERSION or "0.3"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD,
-- Gentoo's Manifest and Fedora's sources file (sha512; Arch Linux builds
-- the tag from git). Upstream publishes no signature.
local sha512 =
	"41aae6b0a3d359335728a49537a42a4573de9f2d3d39ad875cda501be88307bf6d63060f19efed34e65bb5a5b08ec22299e21e2047d1963b55d280ca91f5f6fa"

-- libopusenc, Xiph.Org's high-level API for writing .opus files (Ogg
-- encapsulation, comments, pictures and chaining around libopus), as Arch
-- Linux builds it, shared only and without the Doxygen API reference.
-- @main/opus-tools' opusenc writes its files with it. Split:
--   main: libopusenc.so.0
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "libopusenc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "High-level API for encoding .opus files",
	website = "https://opus-codec.org/",
	git = "https://gitlab.xiph.org/xiph/libopusenc",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Xiph.Org Foundation",
		website = "https://opus-codec.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libopusenc.so" },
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
			libs = { "libopusenc.so.0" },
			hints = { dnf = "libopusenc", pacman = "libopusenc", apt = "libopusenc0" },
		},
	},
	tags = { "c", "library", "audio", "opus", "ogg" },
	sources = {
		{
			url = "https://downloads.xiph.org/releases/opus/libopusenc-" .. version .. ".tar.gz",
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
					"zoi:@core/opus:dev",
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
					"zoi:@core/opus",
				},
			},
			dev = {
				required = {
					"zoi:@core/opus:dev",
					"zoi:@main/libopusenc",
				},
			},
		},
	},
})

local src = "libopusenc-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-doc" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives and no copies of COPYING and README in /usr/share/doc.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libopusenc.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libopusenc.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's example encodes a second of 44.1 kHz stereo noise into
		-- an Ogg Opus file.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			w="$(mktemp -d "$PWD/opusenc-test.XXXXXX")"
			head -c 176400 /dev/urandom > "$w/in.raw"
			"$SRC/examples/opusenc_example" "$w/in.raw" "$w/out.opus"
			head -c 4 "$w/out.opus" | grep -q OggS
			grep -q OpusHead "$w/out.opus"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/opus/opusenc.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libopusenc)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
