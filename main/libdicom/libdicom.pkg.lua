local version = ZOI.VERSION or "1.3.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file
-- (SHA512). Arch Linux builds the git tag. Upstream signs nothing.
local sha512 =
	"8b293e948a559429aa10c29b00e2e6443156682d414446efe9c34feb58f65864dd01116c7f9139572975ce827afe016579467495c1b2c3a6d55dff84f8113319"

-- libdicom, a C library and tools for reading DICOM data sets, as Arch
-- Linux builds it: Meson, uthash, and upstream's tests (with Check).
-- main/openslide reads DICOM whole-slide images with it.
--   main: libdicom.so.1, dcm-dump and dcm-getframe
--   dev:  the headers, .so link and pkg-config file

metadata({
	name = "libdicom",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library and tools for reading DICOM data sets",
	website = "https://github.com/ImagingDataCommons/libdicom",
	git = "https://github.com/ImagingDataCommons/libdicom",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Imaging Data Commons developers",
		website = "https://github.com/ImagingDataCommons/libdicom",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dcm-dump", "dcm-getframe" },
		dev = {},
	},
	sub_provides = {
		main = { "libdicom.so" },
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
			libs = { "libdicom.so.1" },
			hints = { dnf = "libdicom", pacman = "libdicom", apt = "libdicom1" },
		},
	},
	tags = { "c", "library", "medical", "dicom", "image" },
	sources = {
		{
			url = "https://github.com/ImagingDataCommons/libdicom/releases/download/v"
				.. version
				.. "/libdicom-"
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
					"zoi:@core/check",
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@main/uthash",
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
					"zoi:@main/libdicom",
				},
			},
		},
	},
})

local src = "libdicom-" .. version
local dev_files = { "usr/include", "usr/lib/libdicom.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dtests=true" })
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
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
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- tools dump a test file from the source tree.
		main = [[
			meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/dcm-dump" "$SRC/data/test_files/ct_brain_single.dcm" | grep -q .
		]],
		dev = [[
			test -f "$ROOT/usr/include/dicom/dicom.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libdicom)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
