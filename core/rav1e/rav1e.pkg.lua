local version = ZOI.VERSION or "0.8.1"
local files = REQUIRE("files")
local sh = REQUIRE("sh")
-- Upstream publishes no signature. The source is GitHub's archive of the
-- tag (it has the Cargo.lock); the hash matches Alpine Linux's APKBUILD
-- (sha512).
local sha512 =
	"011094d90d794f172bb8a067109d3a7284e6972ebaf72f4d620c96b0d9e1bf8af7d695fdc12af6afe53dfbb4a168209805d9e0438c6b7286e833838092ee89a5"

-- As Arch Linux builds it: the rav1e program and the C library (cargo-c),
-- with Arch Linux's features (binaries, asm, threading, signal_support),
-- shared only. core/ffmpeg links it (--enable-librav1e).

metadata({
	name = "rav1e",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast and safe AV1 video encoder",
	website = "https://github.com/xiph/rav1e",
	git = "https://github.com/xiph/rav1e",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Xiph.Org Foundation and the rav1e contributors",
		website = "https://github.com/xiph/rav1e",
	},
	-- main: librav1e.so.0.8 and the rav1e program
	-- dev: the headers, librav1e.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "rav1e" },
		dev = {},
	},
	sub_provides = {
		main = { "librav1e.so" },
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
			commands = { "rav1e" },
			hints = { dnf = "rav1e", pacman = "rav1e", apt = "rav1e" },
		},
	},
	tags = { "rust", "library", "cli", "video", "codec", "av1" },
	sources = {
		{
			url = "https://github.com/xiph/rav1e/archive/v" .. version .. ".tar.gz",
			name = "rav1e-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cargo-c",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/nasm",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/rav1e",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		FEATURES = "binaries,asm,threading,signal_support",
	},
}

function prepare()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "rav1e-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "rav1e-$VER"
		cargo build --release --frozen --no-default-features --features "$FEATURES"
		cargo cbuild --release --frozen --no-default-features --features "$FEATURES" \
			--prefix=/usr --libdir=/usr/lib --library-type cdylib
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "rav1e-$VER"
		cargo cinstall --release --frozen --no-default-features --features "$FEATURES" \
			--prefix=/usr --libdir=/usr/lib --library-type cdylib --destdir "$ROOT"
		install -D -m755 target/release/rav1e "$ROOT/usr/bin/rav1e"
	]],
		opts
	)
	if sub == "main" then
		files.keep({ "usr/lib/librav1e.so.*", "usr/bin" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/librav1e.so", "usr/lib/pkgconfig" })
	end

	zlicense("rav1e-" .. version .. "/LICENSE")
	zlicense("rav1e-" .. version .. "/PATENTS")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged rav1e encodes two grey 64x64 frames (Y4M) to AV1.
		main = [[
			"$ROOT/usr/bin/rav1e" --version | grep -qF "$VER"
			w="$(mktemp -d "$PWD/rav1e-test.XXXXXX")"
			{
				printf 'YUV4MPEG2 W64 H64 F25:1 Ip A1:1 C420jpeg\n'
				for i in 1 2; do printf 'FRAME\n'; head -c 6144 /dev/zero | tr '\0' '\200'; done
			} > "$w/in.y4m"
			"$ROOT/usr/bin/rav1e" -s 10 -o "$w/out.ivf" "$w/in.y4m"
			test -s "$w/out.ivf"
			rm -rf "$w"
			ls "$ROOT"/usr/lib/librav1e.so.0* >/dev/null
		]],
		dev = [[
			test -f "$ROOT/usr/include/rav1e/rav1e.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" rav1e
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
