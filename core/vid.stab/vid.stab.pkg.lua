local version = ZOI.VERSION or "1.1.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for GitHub's archive of
-- the tag. Upstream publishes no signature.
local sha512 =
	"62ecd5732dda9571854472dc98b90aa97111c312c5d09204220cfc1b4e0851c540aec1d95ea7c358b9f1372d78c9e8e54755fd66b490bad2ca19dc40efd0e4be"

-- As Arch Linux builds it (CMake, OpenMP, shared; the policy minimum CMake 4
-- needs for upstream's old CMakeLists). core/ffmpeg links it
-- (--enable-libvidstab).

metadata({
	name = "vid.stab",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Video stabilization library",
	website = "https://github.com/georgmartius/vid.stab",
	git = "https://github.com/georgmartius/vid.stab",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Georg Martius and the vid.stab contributors",
		website = "https://github.com/georgmartius/vid.stab",
	},
	-- main: libvidstab.so.1.2
	-- dev: the headers, libvidstab.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libvidstab.so" },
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
			libs = { "libvidstab.so.1.2" },
			hints = { dnf = "vid.stab", pacman = "vid.stab", apt = "libvidstab1.1" },
		},
	},
	tags = { "c", "library", "video", "filter" },
	sources = {
		{
			url = "https://github.com/georgmartius/vid.stab/archive/v" .. version .. ".tar.gz",
			name = "vid.stab-v" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libgomp",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/vid.stab",
				},
			},
		},
	},
})

local src = "vid.stab-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib \
				-DCMAKE_BUILD_TYPE=None -DCMAKE_POLICY_VERSION_MINIMUM=3.5
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files.
	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	if sub == "main" then
		files.keep({ "usr/lib/libvidstab.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libvidstab.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library's soname, OpenMP linkage and API.
		main = [[
			readelf -d "$ROOT"/usr/lib/libvidstab.so.1.* | grep -q 'libgomp'
			readelf -Ws --dyn-syms "$ROOT"/usr/lib/libvidstab.so.1.* | grep -q ' vsMotionDetectInit$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/vid.stab/libvidstab.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" vidstab
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
