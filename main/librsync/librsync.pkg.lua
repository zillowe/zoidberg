local version = ZOI.VERSION or "2.3.4"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v2.3.4 tag; the hash matches Arch Linux's
-- PKGBUILD (sha256). Upstream does not sign it.
local sha256 = "a0dedf9fff66d8e29e7c25d23c1f42beda2089fb4eac1b36e6acd8a29edfbd1f"

-- librsync, the rsync delta algorithm as a library (kitty's file transfer
-- kitten and its `transfer` protocol use it), with the rdiff tool, built as
-- Arch Linux builds it with CMake (release build, popt for rdiff), and
-- upstream's tests in test().
-- Split into main (the library, rdiff and their man pages) and dev
-- (headers and the .so link).

metadata({
	name = "librsync",
	repo = "main",
	version = version,
	-- Arch Linux's epoch, from an earlier version scheme.
	epoch = 1,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for calculating and applying network deltas",
	website = "https://librsync.github.io/",
	git = "https://github.com/librsync/librsync",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Martin Pool, Donovan Baarda and the librsync contributors",
		website = "https://github.com/librsync/librsync",
	},
	-- main: librsync.so.2 and rdiff
	-- dev: the headers and librsync.so
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "rdiff" },
		dev = {},
	},
	sub_provides = {
		main = { "librsync.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "librsync.so.2" },
			hints = { dnf = "librsync", pacman = "librsync", apt = "librsync2" },
		},
		dev = {
			hints = { dnf = "librsync-devel", pacman = "librsync", apt = "librsync-dev" },
		},
	},
	tags = { "c", "library", "rsync", "delta" },
	sources = {
		{
			url = "https://github.com/librsync/librsync/archive/v" .. version .. "/librsync-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/popt",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/popt",
				},
			},
			dev = {
				required = {
					"zoi:@main/librsync",
				},
			},
		},
	},
})

local src = "librsync-" .. version

function build()
	once.run("built", function()
		sh.run(
			[[
			cmake -S "$SRC" -B build -G Ninja \
				-DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr -DCMAKE_INSTALL_LIBDIR=lib
			cmake --build build -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[DESTDIR="$ROOT" cmake --install build]])
	if sub == "main" then
		files.remove({ "usr/include", "usr/lib/librsync.so" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/librsync.so" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch's `make check`), then the staged rdiff:
		-- a signature, a delta against it and the patched file, which
		-- matches the new one.
		main = [[
			cmake --build build --target check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			R="$ROOT/usr/bin/rdiff"
			T="$(mktemp -d "$PWD/rdiff-test.XXXXXX")"
			seq 1 5000 > "$T/old"
			{ seq 1 2500; echo zoidberg; seq 2501 5000; } > "$T/new"
			"$R" signature "$T/old" "$T/sig"
			"$R" delta "$T/sig" "$T/new" "$T/delta"
			"$R" patch "$T/old" "$T/delta" "$T/out"
			cmp "$T/new" "$T/out"
			rm -rf "$T"
		]],
		dev = [[
			test -f "$ROOT/usr/include/librsync.h"
			test -L "$ROOT/usr/lib/librsync.so"
		]],
	}
	sh.run(checks[sub], {})
	return true
end
