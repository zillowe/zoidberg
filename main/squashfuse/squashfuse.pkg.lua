local version = ZOI.VERSION or "0.6.5"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file (SHA512). Upstream signs nothing (Arch Linux builds the git tag).
local sha512 =
	"b0cee466ac7bcb5533e175eddef219afa880c54d9e06d97045b7842bbfc371f65a3884da1cac9f73b5cf0b396da128b8b4bfb70c64416da1b4507448b355b67c"

-- squashfuse, which mounts SquashFS images through FUSE without root, as
-- Arch Linux builds it: the build system is generated (autoreconf), FUSE 3
-- (the high-level squashfuse and the low-level squashfuse_ll), zlib, xz,
-- LZ4 and Zstandard decompression (LZO is off: Arch Linux does not link
-- it), shared libraries linked with --as-needed, and the internal headers
-- installed under /usr/include/squashfuse as Arch Linux does
-- (@main/libappimage builds on them). Upstream's tests (make check) run in
-- test(), as Alpine Linux's check() runs them (Arch Linux does not).
--   main: the programs, libraries and manual pages
--   dev:  the headers, .so links and pkg-config files

metadata({
	name = "squashfuse",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "FUSE filesystem to mount squashfs archives",
	website = "https://github.com/vasi/squashfuse",
	git = "https://github.com/vasi/squashfuse",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dave Vasilevsky and the squashfuse contributors",
		website = "https://github.com/vasi/squashfuse",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "squashfuse", "squashfuse_ll" },
		dev = {},
	},
	sub_provides = {
		main = { "libsquashfuse.so", "libsquashfuse_ll.so" },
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
			libs = { "libsquashfuse.so.0" },
			commands = { "squashfuse" },
			hints = { dnf = "squashfuse", pacman = "squashfuse", apt = "squashfuse" },
		},
	},
	tags = { "c", "fuse", "squashfs", "filesystem", "library" },
	sources = {
		{
			url = "https://github.com/vasi/squashfuse/archive/" .. version .. "/squashfuse-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/lz4",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/fuse3",
					"zoi:@core/glibc",
					"zoi:@core/lz4",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			dev = {
				required = {
					"zoi:@core/fuse3",
					"zoi:@main/squashfuse",
				},
			},
		},
	},
})

local src = "squashfuse-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libsquashfuse.so",
	"usr/lib/libsquashfuse_ll.so",
	"usr/lib/pkgconfig",
}

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
		autotools.configure(src, { "--disable-static", "--without-lzo" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	-- It is built with FUSE 3; upstream's pkg-config file names FUSE 2.
	sh.run([[sed -i 's/^Requires.private: fuse$/Requires.private: fuse3/' "$ROOT/usr/lib/pkgconfig/squashfuse_ll.pc"]])
	-- The internal headers too, as Arch Linux installs them.
	sh.run([[install -Dm644 "$SRC"/*.h -t "$ROOT/usr/include/squashfuse"]], { SRC = src })
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		autotools.check(src)
	end
	local checks = {
		main = [[
			test -x "$ROOT/usr/bin/squashfuse"
			test -x "$ROOT/usr/bin/squashfuse_ll"
			test -e "$ROOT/usr/lib/libsquashfuse.so.0"
			test -e "$ROOT/usr/lib/libsquashfuse_ll.so.0"
			readelf -d "$ROOT/usr/bin/squashfuse_ll" | grep -q 'libfuse3'
			readelf -d "$ROOT/usr/lib/libsquashfuse.so.0" | grep -q 'libzstd'
			ls "$ROOT"/usr/share/man/man1/squashfuse.1* >/dev/null
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/squashfuse/squashfuse.h"
			test -f "$ROOT/usr/include/squashfuse/fs.h"
			test -L "$ROOT/usr/lib/libsquashfuse.so"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" squashfuse squashfuse_ll
		]],
	}
	sh.run(checks[sub])
	return true
end
