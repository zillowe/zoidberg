local version = ZOI.VERSION or "2.7.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v2.7.0 tag; the hash matches Gentoo's Manifest
-- (SHA512); Arch Linux's sha256sums list the same archive. Upstream
-- publishes no signature.
local sha512 =
	"caa52cbc73e9b6096c5ba4066d85d34ea63e81573c36d06ccd3f54ba34d95b133b5c507fc6e1ba81552673de01bed50c35de4b90428b4da9942ade442bd47a13"

-- Cisco's H.264 encoder and decoder, built from source as Arch Linux does:
-- upstream's Makefile (it picks the architecture from uname, with nasm
-- assembly on x86), the shared library and the h264enc/h264dec tools.
-- main has libopenh264.so.N and the tools; dev the headers, .so link and
-- pkg-config file. Qt WebEngine's Chromium uses it for WebRTC H.264
-- (system openh264).
-- Not run: upstream's tests (make test), which build a bundled GoogleTest
-- release from a second archive. test() decodes one of upstream's
-- conformance streams instead.

metadata({
	name = "openh264",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "H.264 encoder and decoder",
	website = "https://www.openh264.org/",
	git = "https://github.com/cisco/openh264",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Cisco Systems and the OpenH264 contributors",
		website = "https://www.openh264.org/",
	},
	-- main: libopenh264.so.N, h264enc and h264dec
	-- dev: the headers, libopenh264.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "h264enc", "h264dec" },
		dev = {},
	},
	sub_provides = {
		main = { "libopenh264.so" },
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
			hints = { dnf = "openh264", pacman = "openh264", apt = "libopenh264-8" },
		},
	},
	tags = { "c++", "library", "video", "codec", "h264" },
	sources = {
		{
			url = "https://github.com/cisco/openh264/archive/v" .. version .. ".tar.gz",
			name = "openh264-" .. version .. ".tar.gz",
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
					-- x86 assembly (the Makefile uses it on x86 only)
					"zoi:@core/nasm",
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
					"zoi:@main/openh264",
				},
			},
		},
	},
})

local src = "openh264-" .. version
local dev_files = { "usr/include", "usr/lib/libopenh264.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" -j"$(nproc)" PREFIX=/usr]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" PREFIX=/usr install-shared
		install -Dm755 "$SRC/h264dec" "$SRC/h264enc" -t "$ROOT/usr/bin"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Decode one of upstream's test streams with the staged h264dec and
		-- library; the output must hold frames.
		main = [[
			ls "$ROOT"/usr/lib/libopenh264.so.* >/dev/null
			stream=$(ls "$SRC"/res/*.264 | head -n 1)
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/h264dec" "$stream" out.yuv
			test -s out.yuv
			rm out.yuv
		]],
		dev = [[
			test -f "$ROOT/usr/include/wels/codec_api.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" openh264
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
