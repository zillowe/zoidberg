local version = ZOI.VERSION or "0.10.5"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, which has no signature. No distribution
-- publishes a hash of this version: this one is of the download.
local sha512 =
	"01e0b2b6f44cc92d7d4bb28281c6da1e55e9615652236ca8ab1e7870415002351ac0a6abf6e229519e196c4c099191ed8f338ab75ef0a86fe715a8bb5b1b2bd0"

-- Complex text layout (bidirectional text with FriBidi, shaping with
-- HarfBuzz, FreeType fonts), as Arch Linux builds it with the API reference
-- (gtk-doc), for ImageMagick's text rendering. Upstream's tests run in
-- test().
-- Split into main (libraqm), dev (header, .so link and pkg-config file)
-- and docs (the API reference).

metadata({
	name = "libraqm",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library that encapsulates the logic for complex text layout",
	website = "https://github.com/HOST-Oman/libraqm",
	git = "https://github.com/HOST-Oman/libraqm",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Khaled Hosny, HOST-Oman and the raqm contributors",
		website = "https://github.com/HOST-Oman/libraqm",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libraqm.so" },
		dev = {},
		docs = {},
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
			libs = { "libraqm.so.0" },
			hints = { dnf = "libraqm", pacman = "libraqm", apt = "libraqm0" },
		},
	},
	tags = { "c", "library", "text", "layout", "bidi" },
	sources = {
		{
			url = "https://github.com/HOST-Oman/libraqm/releases/download/v"
				.. version
				.. "/raqm-"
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
					"zoi:@core/freetype2",
					"zoi:@core/fribidi:dev",
					"zoi:@core/gcc",
					"zoi:@core/gtk-doc",
					"zoi:@core/harfbuzz",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					-- upstream's test runner
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/fribidi",
					"zoi:@core/glibc",
					"zoi:@core/harfbuzz",
				},
			},
			dev = {
				required = {
					"zoi:@core/freetype2",
					"zoi:@core/fribidi:dev",
					"zoi:@core/harfbuzz",
					"zoi:@main/libraqm",
				},
			},
			docs = {},
		},
	},
})

local src = "raqm-" .. version
local dev_files = { "usr/include", "usr/lib/libraqm.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Ddocs=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/gtk-doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/gtk-doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's layout tests (Arabic, Hebrew, mixed directions and
		-- line breaking with its test fonts), then the staged library.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libraqm.so.0"
			readelf -d "$ROOT/usr/lib/libraqm.so.0" | grep -q 'libfribidi'
			readelf -d "$ROOT/usr/lib/libraqm.so.0" | grep -q 'libharfbuzz'
		]],
		dev = [[
			test -f "$ROOT/usr/include/raqm.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion raqm)" = "$VER"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/raqm/index.html"]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
