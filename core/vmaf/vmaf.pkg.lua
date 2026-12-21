local version = ZOI.VERSION or "3.2.1"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest (SHA512; Arch Linux's sha256 pins the
-- same file) for GitHub's archive of the tag. Upstream publishes no
-- signature.
local sha512 =
	"392b7289bc18653548c62e763ab8398084a6d32f73c3662495e2b39b02d5b4aa5d4ebaebba329cbb331691b0564f9d0298cdb011b3fe5dfdaf2b89ed50c59d70"

-- As Arch Linux builds it: libvmaf with Meson (no AVX-512 kernels, the
-- default models built in), the vmaf tool, upstream's tests (xxd from vim
-- embeds the test models). Arch Linux also copies the model files to
-- /usr/share/model; they are compiled into the library, so that is left
-- out. core/ffmpeg links it (--enable-libvmaf).

metadata({
	name = "vmaf",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Perceptual video quality assessment algorithm (VMAF)",
	website = "https://github.com/Netflix/vmaf",
	git = "https://github.com/Netflix/vmaf",
	license = "BSD-2-Clause-Patent",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Netflix and the VMAF contributors",
		website = "https://github.com/Netflix/vmaf",
	},
	-- main: libvmaf.so.3 and the vmaf tool
	-- dev: the headers, libvmaf.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "vmaf" },
		dev = {},
	},
	sub_provides = {
		main = { "libvmaf.so" },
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
			libs = { "libvmaf.so.3" },
			hints = { dnf = "libvmaf", pacman = "vmaf", apt = "libvmaf3" },
		},
	},
	tags = { "c", "library", "cli", "video", "quality" },
	sources = {
		{
			url = "https://github.com/Netflix/vmaf/archive/v" .. version .. ".tar.gz",
			name = "vmaf-" .. version .. ".tar.gz",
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
					"zoi:@core/meson",
					"zoi:@core/nasm",
					"zoi:@core/ninja",
					-- xxd, which embeds the built-in models
					"zoi:@core/vim",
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
					"zoi:@core/vmaf",
				},
			},
		},
	},
})

local src = "vmaf-" .. version

function build()
	once.run("built", function()
		meson.setup(src .. "/libvmaf", "build", { "-Denable_avx512=false", "-Ddefault_library=shared" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libvmaf.so.*", "usr/bin" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libvmaf.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged tool scores a clip against
		-- itself (two grey 64x64 frames, Y4M).
		main = [[
			meson test -C build --print-errorlogs --no-rebuild
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			w="$(mktemp -d "$PWD/vmaf-test.XXXXXX")"
			{
				printf 'YUV4MPEG2 W64 H64 F25:1 Ip A1:1 C420jpeg\n'
				for i in 1 2; do printf 'FRAME\n'; head -c 6144 /dev/zero | tr '\0' '\200'; done
			} > "$w/in.y4m"
			"$ROOT/usr/bin/vmaf" -r "$w/in.y4m" -d "$w/in.y4m" -o "$w/out.xml"
			grep -q 'vmaf' "$w/out.xml"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libvmaf/libvmaf.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libvmaf
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
