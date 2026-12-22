local version = ZOI.VERSION or "1.0.24"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD and Alpine Linux's APKBUILD
-- (sha512). Upstream publishes no signature.
local sha512 =
	"d9563a81f0911ac01c7dd2b9c33a18f57c2978d0f446f942d89718286c552fce353c2a2b38e5587d9c51d01c08f4f53fd4c2f8ebff99597dd8488a7c2c5c064f"

-- As Arch Linux builds it: upstream's Makefile with Arch Linux's patches
-- (patches/, matching its sha512sums): a shared libgsm.so.1 instead of the
-- static library, and toast's links installed properly. Split:
--   main:  libgsm.so.1, toast, untoast and tcat with their manual pages
--   dev:   the header, libgsm.so and the API manual pages
-- core/ffmpeg links it (--enable-libgsm).

metadata({
	name = "gsm",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Shared library for GSM 06.10 lossy speech compression",
	website = "https://www.quut.com/gsm/",
	license = "TU-Berlin-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jutta Degener and Carsten Bormann (Technische Universität Berlin)",
		website = "https://www.quut.com/gsm/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "tcat", "toast", "untoast" },
		dev = {},
	},
	sub_provides = {
		main = { "libgsm.so" },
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
			libs = { "libgsm.so.1" },
			hints = { dnf = "gsm", pacman = "gsm", apt = "libgsm1" },
		},
	},
	tags = { "c", "library", "cli", "audio", "codec", "speech" },
	sources = {
		{
			url = "https://www.quut.com/gsm/gsm-" .. version .. ".tar.gz",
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
					"zoi:@core/patch",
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
					"zoi:@core/gsm",
				},
			},
		},
	},
})

-- 1.0.24 unpacks to gsm-1.0-pl24.
local src = "gsm-" .. version:match("^(.*)%.%d+$") .. "-pl" .. version:match("(%d+)$")

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -p0 -i "$PKGLUADIR/patches/gsm-shared.patch"
			patch -d "$SRC" -p0 -i "$PKGLUADIR/patches/gsm-fix-toast-install.patch"
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" CCFLAGS="-c ${CFLAGS:-} -fPIC"]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole (upstream's install variables, as Arch Linux), then
	-- each sub-package keeps its files.
	sh.run(
		[[
		install -m755 -d "$ROOT"/usr/bin "$ROOT"/usr/lib "$ROOT"/usr/include/gsm \
			"$ROOT"/usr/share/man/man1 "$ROOT"/usr/share/man/man3
		make -C "$SRC" -j1 INSTALL_ROOT="$ROOT/usr" GSM_INSTALL_INC="$ROOT/usr/include/gsm" \
			GSM_INSTALL_MAN="$ROOT/usr/share/man/man3" TOAST_INSTALL_MAN="$ROOT/usr/share/man/man1" install
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.keep({ "usr/lib/libgsm.so.*", "usr/bin", "usr/share/man/man1" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libgsm.so", "usr/share/man/man3" })
	end

	zlicense(src .. "/COPYRIGHT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- 100 frames of 16-bit silence through toast (33 bytes a frame)
		-- and back through untoast.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			w="$(mktemp -d "$PWD/gsm-test.XXXXXX")"
			head -c 32000 /dev/zero > "$w/in.raw"
			"$ROOT/usr/bin/toast" -l -c "$w/in.raw" > "$w/out.gsm"
			test "$(wc -c < "$w/out.gsm")" -eq 3300
			"$ROOT/usr/bin/untoast" -l -c "$w/out.gsm" > "$w/back.raw"
			test "$(wc -c < "$w/back.raw")" -eq 32000
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/gsm/gsm.h"
			test -L "$ROOT/usr/lib/libgsm.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
