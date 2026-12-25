local version = ZOI.VERSION or "0.1.9"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Alpine Linux's APKBUILD (sha512; Arch Linux pins it by sha256). Upstream
-- signs nothing.
local sha512 =
	"476380c71454ef2ad8ebfdc35caa88d49522d60a92098f1581944a699287020440b8a173a1e79c990a78ccd070a1598d0b884598826930c6edcc29c16dc40fa9"

-- The libusb-0.1 API on top of @core/libusb (1.0), as Arch Linux builds it
-- (no static library). Old programs and HP's printer plug-in
-- (@extra/hplip-plugin) link libusb-0.1.so.4. main has the library; dev the
-- header, .so link, pkg-config file and libusb-config.

metadata({
	name = "libusb-compat",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "libusb-0.1 compatibility layer on top of libusb-1.0",
	website = "https://github.com/libusb/libusb-compat-0.1",
	git = "https://github.com/libusb/libusb-compat-0.1",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libusb contributors",
		website = "https://libusb.info/",
	},
	-- main: libusb-0.1.so.4
	-- dev: usb.h, libusb.so, the pkg-config file and libusb-config
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "libusb-config" },
	},
	sub_provides = {
		main = { "libusb-0.1.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		main = {
			libs = { "libusb-0.1.so.4" },
			hints = { dnf = "libusb-compat-0.1", pacman = "libusb-compat", apt = "libusb-0.1-4" },
		},
	},
	tags = { "c", "library", "usb", "compatibility" },
	sources = {
		{
			url = "https://github.com/libusb/libusb-compat-0.1/releases/download/v"
				.. version
				.. "/libusb-compat-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/libusb",
					"zoi:@core/make",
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
					"zoi:@core/libusb",
				},
			},
			dev = {
				required = {
					"zoi:@core/bash",
					"zoi:@main/libusb-compat",
				},
			},
		},
	},
})

local src = "libusb-compat-" .. version
local dev_files = { "usr/include", "usr/lib/libusb.so", "usr/lib/pkgconfig", "usr/bin" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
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
		-- Upstream's checks (as Alpine Linux's check()), then the staged
		-- library: the 0.1 API, on top of libusb-1.0.
		main = [[
			make -C "$SRC" check
			lib="$ROOT/usr/lib/libusb-0.1.so.4"
			test -e "$lib"
			nm -D --defined-only "$lib" | grep -q ' usb_find_busses$'
			# It loads libusb-1.0 with dlopen, by this name.
			grep -qaF 'libusb-1.0.so.0' "$lib"
		]],
		dev = [[
			test -f "$ROOT/usr/include/usb.h"
			# The version of libusb 0.1 it stands in for.
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libusb)" = 0.1.12
			test -x "$ROOT/usr/bin/libusb-config"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
