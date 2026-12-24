local version = ZOI.VERSION or "0.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Xiph's GitLab archive of the v0.2 tag, as Arch Linux downloads it, and
-- the trained model that release names (its model_version file), from
-- Xiph's media server; both hashes match Arch Linux's PKGBUILD (sha512),
-- the model's also Fedora's sources file (which names it by its full
-- SHA-256, 4ac81c5c...). Upstream signs nothing.
local sha512 =
	"930aa892299edbc1d512803df6b845ea6164eb498cacdab9970e5ae799bc6cf3c8c94d2b9576955fb9a2d8aa13a6d255e58fb99d0367a0d0ef842a1cb938e674"
local model = "0b50c45"
local model_sha512 =
	"c15fef7c88d86264a29a3dab14d94bde769da68f255d131d135f6a40d94037b1ffe521f9e0a26339114750dbdd7cf774c3185ba40279c74200fb32732f57db8b"

-- RNNoise, Xiph's recurrent-neural-network noise suppression library, as
-- Arch Linux builds it: the release with its trained model built in, and
-- (on x86-64) the run-time CPU detection that picks the AVX2/SSE4.1
-- kernels. MLT's rnnoise filter (@main/mlt, Kdenlive's noise suppression)
-- uses it. Upstream's tests (make check) and a denoising run of the
-- example program over generated audio run in test().
--   main: librnnoise
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "rnnoise",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A noise suppression library based on a recurrent neural network",
	website = "https://gitlab.xiph.org/xiph/rnnoise",
	git = "https://gitlab.xiph.org/xiph/rnnoise",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Xiph.Org Foundation",
		website = "https://xiph.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "librnnoise.so" },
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
			libs = { "librnnoise.so.0" },
			hints = { dnf = "rnnoise", pacman = "rnnoise" },
		},
	},
	tags = { "c", "library", "audio", "noise-suppression" },
	sources = {
		{
			url = "https://gitlab.xiph.org/xiph/rnnoise/-/archive/v" .. version .. "/rnnoise-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://media.xiph.org/rnnoise/models/rnnoise_data-" .. model .. ".tar.gz",
			sha512 = model_sha512,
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
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/rnnoise",
				},
			},
		},
	},
})

local src = "rnnoise-v" .. version
local dev_files = {
	"usr/include",
	"usr/lib/librnnoise.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		-- As Arch Linux: the model's sources go into the tree.
		sh.run(
			[[
			cp -a src/. "$SRC/src/"
			cd "$SRC" && autoreconf -isf
		]],
			{ SRC = src }
		)
		local flags = { "--disable-static", "--disable-doc" }
		if SYSTEM.ARCH == "amd64" then
			table.insert(flags, "--enable-x86-rtcd")
		end
		autotools.configure(src, flags)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete; rm -rf "$ROOT/usr/share/doc"]])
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
		-- Upstream's tests; then the example denoises a second of noisy
		-- 48 kHz audio (raw 16-bit PCM).
		main = [[
			make -C "$SRC" -j"$(nproc)" check
			test -e "$ROOT/usr/lib/librnnoise.so.0"
			nm -D "$ROOT/usr/lib/librnnoise.so.0" | grep -q ' T rnnoise_process_frame'
			demo="$(find "$SRC/examples" -maxdepth 2 -type f -name 'rnnoise_demo' -perm -u+x | head -1)"
			if [ -n "$demo" ]; then
				head -c 96000 /dev/urandom > noise.pcm
				LD_LIBRARY_PATH="$ROOT/usr/lib" "$demo" noise.pcm denoised.pcm
				test -s denoised.pcm
			fi
		]],
		dev = [[
			test -f "$ROOT/usr/include/rnnoise.h"
			pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --exists rnnoise
			test -L "$ROOT/usr/lib/librnnoise.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
