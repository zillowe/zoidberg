local version = ZOI.VERSION or "1.0.8"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset); the hash matches
-- Fedora's sources file (sha512). Upstream signs nothing.
local sha512 =
	"d8485788d9c41262223d69688a78a7529305585efd4ef90ea4ff21b53d226f7145ca793f92ff53bc503b606f4d546378268145ad4abf2b82351741b028269d22"

-- The composefs image format and tools (mkcomposefs, mount.composefs,
-- composefs-info) and libcomposefs, which libostree uses for
-- content-addressed, fs-verity checked deployments, as Arch Linux builds
-- it, with upstream's tests in test(). Split into main (the tools and the
-- library) and dev (headers, .so link and pkg-config file).
-- Off: the manual pages, written in Markdown for go-md2man, which is not
-- packaged (Arch Linux builds them).

metadata({
	name = "composefs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A file system for mounting container images",
	website = "https://github.com/containers/composefs",
	git = "https://github.com/containers/composefs",
	-- As Arch Linux: libcomposefs LGPL, the tools GPL-2.0-or-later OR
	-- Apache-2.0, the hash code BSD-2-Clause OR GPL-2.0-or-later, the tests
	-- GPL-3.0-or-later.
	license = "LGPL-2.1-or-later AND (BSD-2-Clause OR GPL-2.0-or-later) AND (GPL-2.0-only OR Apache-2.0) AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexander Larsson, Giuseppe Scrivano and the composefs contributors",
		website = "https://github.com/containers/composefs",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "mkcomposefs", "composefs-info", "mount.composefs" },
		dev = {},
	},
	sub_provides = {
		main = { "libcomposefs.so" },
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
			libs = { "libcomposefs.so.1" },
			commands = { "mkcomposefs" },
			hints = { dnf = "composefs", pacman = "composefs", apt = "composefs" },
		},
	},
	tags = { "c", "filesystem", "container", "library", "ostree" },
	sources = {
		{
			url = "https://github.com/containers/composefs/releases/download/v"
				.. version
				.. "/composefs-"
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
					-- The FUSE test helper (not installed).
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/libcap",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					-- The test suite.
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/openssl",
				},
			},
			dev = {
				required = {
					"zoi:@main/composefs",
				},
			},
		},
	},
})

local src = "composefs-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libcomposefs.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", { "-Dman=disabled", "-Dfuse=enabled" })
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

	zlicense(src .. "/COPYING")
	zlicense(src .. "/BSD-2-Clause.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then an image built
		-- and read back with the staged tools.
		main = [[
			meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			mkdir -p cfs-tree/sub
			echo zoi > cfs-tree/sub/file
			"$ROOT/usr/bin/mkcomposefs" cfs-tree cfs-test.img
			"$ROOT/usr/bin/composefs-info" ls cfs-test.img | grep -q 'sub/file'
			test -x "$ROOT/usr/bin/mount.composefs"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libcomposefs/lcfs-writer.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" composefs
		]],
	}
	sh.run(checks[sub])
	return true
end
