local version = ZOI.VERSION or "1.0.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Fedora's sources file
-- (sha512). Upstream signs nothing (Arch Linux builds the git tag).
local sha512 =
	"5d683f9ee153f0958d2461f12017abccaf2f92d20dea6b219042f91a28daa5434df9a01315831a882acddbf6e0af1eb106c088f48efabff1c9f38c50f55a323f"

-- Communication with Apple's Tatsu Signing Server (personalized firmware and
-- developer disk images for libimobiledevice), as Arch Linux builds it
-- (libcurl). Split into:
--   main: libtatsu.so.0
--   dev:  its headers, .so link and pkg-config file

metadata({
	name = "libtatsu",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library handling the communication with Apple's Tatsu Signing Server",
	website = "https://libimobiledevice.org/",
	git = "https://github.com/libimobiledevice/libtatsu",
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
		main = { "libtatsu.so" },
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
			libs = { "libtatsu.so.0" },
			hints = { dnf = "libtatsu", pacman = "libtatsu", apt = "libtatsu0" },
		},
	},
	tags = { "c", "library", "apple", "ios" },
	sources = {
		{
			url = "https://github.com/libimobiledevice/libtatsu/releases/download/" .. version .. "/libtatsu-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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
					"zoi:@core/curl",
					"zoi:@core/glibc",
					"zoi:@main/libplist",
				},
			},
			dev = {
				required = {
					"zoi:@main/libplist:dev",
					"zoi:@main/libtatsu",
				},
			},
		},
	},
})

local src = "libtatsu-" .. version
local dev_files = { "usr/include", "usr/lib/libtatsu.so", "usr/lib/pkgconfig" }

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
			test -e "$ROOT/usr/lib/libtatsu.so.0"
			readelf -d "$ROOT/usr/lib/libtatsu.so.0" | grep -q 'libcurl'
		]],
		dev = [[pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libtatsu-1.0]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
