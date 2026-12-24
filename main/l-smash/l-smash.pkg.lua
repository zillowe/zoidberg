local version = ZOI.VERSION or "2.14.5"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Arch Linux's sha256sums.
-- Upstream signs nothing.
local sha256 = "e6f7c31de684f4b89ee27e5cd6262bf96f2a5b117ba938d2d606cf6220f05935"

-- L-SMASH, the ISO base media (MP4/MOV) muxer library and tools, as Arch
-- Linux builds it: its own configure script, shared only, the
-- distribution's compiler flags, and the tools (boxdumper, muxer, remuxer,
-- timelineeditor) under their upstream names. The Makefile's strip is
-- turned off so the debug sub-package gets the symbols. core/x264 writes
-- MP4 files through it.
--   main: liblsmash.so.2 and the tools
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "l-smash",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "MP4 muxer library and tools",
	website = "https://github.com/l-smash/l-smash",
	git = "https://github.com/l-smash/l-smash",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The L-SMASH project",
		website = "https://github.com/l-smash/l-smash",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "boxdumper", "muxer", "remuxer", "timelineeditor" },
		dev = {},
	},
	sub_provides = {
		main = { "liblsmash.so" },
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
			libs = { "liblsmash.so.2" },
			hints = { pacman = "l-smash", apt = "liblsmash2" },
		},
	},
	tags = { "c", "library", "video", "mp4", "muxer" },
	sources = {
		{
			url = "https://github.com/l-smash/l-smash/archive/v" .. version .. ".tar.gz",
			name = "l-smash-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@main/l-smash",
				},
			},
		},
	},
})

local src = "l-smash-" .. version
local dev_files = { "usr/include", "usr/lib/liblsmash.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		sh.run([[
			cd "$SRC"
			./configure \
				--prefix=/usr \
				--enable-shared \
				--disable-static \
				--extra-cflags="${CFLAGS:-}" \
				--extra-ldflags="${LDFLAGS:-}"
			make -j"$(nproc)" STRIP=
		]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" DESTDIR="$ROOT" STRIP= install]], { SRC = src })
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
		-- No upstream tests (nor in Arch Linux): the staged library's
		-- soname and API, and the tools start.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			readelf -d "$ROOT/usr/lib/liblsmash.so.2" | grep -q 'SONAME.*liblsmash.so.2'
			readelf -Ws --dyn-syms "$ROOT/usr/lib/liblsmash.so.2" | grep -q ' lsmash_create_root$'
			out="$("$ROOT/usr/bin/boxdumper" --help 2>&1 || true)"
			printf '%s\n' "$out" | grep -qi 'boxdumper'
			out="$("$ROOT/usr/bin/muxer" --help 2>&1 || true)"
			printf '%s\n' "$out" | grep -qi 'muxer'
		]],
		dev = [[
			test -f "$ROOT/usr/include/lsmash.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" liblsmash
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
