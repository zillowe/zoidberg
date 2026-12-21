local version = ZOI.VERSION or "1.0.18"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's release
-- tarball. Arch Linux builds the signed git tag instead.
local sha512 =
	"c7bf95e6695652ee935afc3067cb7667e77859bb6d27e7fc2b5294e1bc17d1a0c2ed5f7eef709999f7e51ec4475934f0a4abefde79bc3db577ca2f4361c92a1c"

-- As Arch Linux builds it (Meson, the library and the fribidi program),
-- with upstream's tests. The API manual pages stay off: they need c2man,
-- which is not packaged (Arch Linux builds it from git just for them).
-- core/libass and core/ffmpeg (--enable-libfribidi) link it.

metadata({
	name = "fribidi",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Free implementation of the Unicode bidirectional algorithm",
	website = "https://github.com/fribidi/fribidi",
	git = "https://github.com/fribidi/fribidi",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Behdad Esfahbod, Dov Grobgeld and the FriBidi contributors",
		website = "https://github.com/fribidi/fribidi",
	},
	-- main: libfribidi.so.0 and the fribidi program
	-- dev: the headers, libfribidi.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fribidi" },
		dev = {},
	},
	sub_provides = {
		main = { "libfribidi.so" },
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
			libs = { "libfribidi.so.0" },
			hints = { dnf = "fribidi", pacman = "fribidi", apt = "libfribidi0" },
		},
	},
	tags = { "c", "library", "cli", "text", "unicode", "i18n" },
	sources = {
		{
			url = "https://github.com/fribidi/fribidi/releases/download/v"
				.. version
				.. "/fribidi-"
				.. version
				.. ".tar.xz",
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
					"zoi:@core/fribidi",
				},
			},
		},
	},
})

local src = "fribidi-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocs=false", "-Dtests=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.keep({ "usr/lib/libfribidi.so.*", "usr/bin" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libfribidi.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (the Unicode BiDi conformance data), then the
		-- staged program reorders a Hebrew word in a left-to-right line.
		main = [[
			meson test -C build --print-errorlogs --no-rebuild
			printf 'abc \327\251\327\234\327\225\327\235\n' | LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/fribidi" --ltr --nopad \
				| grep -q "$(printf 'abc \327\235\327\225\327\234\327\251')"
		]],
		dev = [[
			test -f "$ROOT/usr/include/fribidi/fribidi.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion fribidi)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
