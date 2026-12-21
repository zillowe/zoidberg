local version = ZOI.VERSION or "2.11.4"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; matches Arch Linux's sha512sums (and
-- Fedora's sources file). Upstream publishes no signature.
local sha512 =
	"19f66bf811b3debf2230debba2f9978c06172444be5fbd8046112e4e01736a81ef302bde66221742d132fd06e4c8167bc79f76a1434a6e7ff16fcd13cf5ef9e7"

-- As Arch Linux builds it: libfaad, libfaad_drm (Digital Radio Mondiale)
-- and the faad tool, upstream's tests. main has the libraries, faad and its
-- manual page; dev the headers, .so links and pkg-config files.

metadata({
	name = "faad2",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Freeware Advanced Audio (AAC) decoder library and tool",
	website = "https://github.com/knik0/faad2",
	git = "https://github.com/knik0/faad2",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Menno Bakker, Nero AG and the FAAD2 developers",
		website = "https://github.com/knik0/faad2",
	},
	-- main: libfaad.so.2, libfaad_drm.so.2 and faad
	-- dev: the headers, .so links and pkg-config files
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "faad" },
		dev = {},
	},
	sub_provides = {
		main = { "faad", "libfaad.so", "libfaad_drm.so" },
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
			libs = { "libfaad.so.2" },
			hints = { dnf = "faad2-libs", pacman = "faad2", apt = "libfaad2" },
		},
	},
	tags = {
		"c",
		"cli",
		"library",
		"audio",
		"codec",
	},
	sources = {
		{
			url = "https://github.com/knik0/faad2/archive/" .. version .. "/faad2-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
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
					"zoi:@main/faad2",
				},
			},
		},
	},
})

local src = "faad2-" .. version
local dev_files = { "usr/include", "usr/lib/libfaad*.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", { "-Wno-dev" })
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
		sh.run([[install -Dm644 "$SRC/AUTHORS" "$SRC/ChangeLog" "$SRC/README" -t "$ROOT/usr/share/doc/faad2"]], { SRC = src })
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then the staged
		-- library and tool.
		main = [[
			cmake -E chdir build ctest --output-on-failure
			test -e "$ROOT/usr/lib/libfaad.so.2"
			test -e "$ROOT/usr/lib/libfaad_drm.so.2"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/faad" -h 2>&1 | grep -qi 'usage'
		]],
		dev = [[
			test -f "$ROOT/usr/include/neaacdec.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion faad2)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
