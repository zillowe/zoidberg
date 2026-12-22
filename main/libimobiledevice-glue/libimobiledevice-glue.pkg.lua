local version = ZOI.VERSION or "1.3.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Alpine Linux's APKBUILD and Fedora's sources file
-- (sha512). Upstream signs nothing (Arch Linux builds the git tag).
local sha512 =
	"d12b853dedec39a28c34c19dc1a2d26e81d9aba0e64d9c7ed03aa921feee5613598a30e9c51bd79d9ec840399a97091525fc5e4c5ac4b20d68ea8c96a35fc7d1"

-- Common code (sockets, threads, utilities) shared by the libimobiledevice
-- libraries and tools, as Arch Linux builds it. Split into:
--   main: libimobiledevice-glue-1.0.so.0
--   dev:  its headers, .so link and pkg-config file

metadata({
	name = "libimobiledevice-glue",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Common code of the libimobiledevice project's libraries and tools",
	website = "https://libimobiledevice.org/",
	git = "https://github.com/libimobiledevice/libimobiledevice-glue",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libimobiledevice project",
		website = "https://libimobiledevice.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libimobiledevice-glue-1.0.so" },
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
			libs = { "libimobiledevice-glue-1.0.so.0" },
			hints = { dnf = "libimobiledevice-glue", pacman = "libimobiledevice-glue", apt = "libimobiledevice-glue-1.0-0" },
		},
	},
	tags = { "c", "library", "apple", "ios" },
	sources = {
		{
			url = "https://github.com/libimobiledevice/libimobiledevice-glue/releases/download/" .. version .. "/libimobiledevice-glue-" .. version .. ".tar.bz2",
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
					"zoi:@core/pkgconf",
					"zoi:@main/libplist:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/libplist",
				},
			},
			dev = {
				required = {
					"zoi:@main/libplist:dev",
					"zoi:@main/libimobiledevice-glue",
				},
			},
		},
	},
})

local src = "libimobiledevice-glue-" .. version
local dev_files = { "usr/include", "usr/lib/libimobiledevice-glue-1.0.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--sysconfdir=/etc", "--localstatedir=/var" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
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
		main = [[
			test -e "$ROOT/usr/lib/libimobiledevice-glue-1.0.so.0"
			readelf -d "$ROOT/usr/lib/libimobiledevice-glue-1.0.so.0" | grep -q 'libplist-2.0'
		]],
		dev = [[pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libimobiledevice-glue-1.0]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
