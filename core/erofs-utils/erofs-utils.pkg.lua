local version = ZOI.VERSION or "1.9.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- kernel.org's snapshot of the release tag, as Arch Linux and Rocky Linux
-- build it; matches Arch's sha512sums. Upstream publishes no signature.
local sha512 =
	"c78fb83a206fa1a313eae3c54134f892a6eafc6839ee689457c5d4b1f5a7d399f9475a160a9c9173221944e8823e665eecfc0d72b2b2a1563250646d091a9176"

-- Tools for EROFS, the Enhanced Read-Only File System (mkparlex can build
-- the live system's image as EROFS instead of SquashFS). As Rocky Linux
-- builds it, with its options (multithreaded mkfs; LZ4, LZMA, zlib and
-- Zstandard compression; UUIDs; xxHash) and its split, and Arch Linux's
-- 64 KiB largest block size and libdeflate (DEFLATE compression and
-- decompression; zlib stays for mkfs.erofs's gzip-wrapped tar input):
--   main: mkfs.erofs, fsck.erofs and dump.erofs
--   fuse: erofsfuse, which mounts an image without the kernel's driver
--         (Rocky's erofs-fuse, Arch's erofsfuse)
-- Without SELinux labels and the remote (S3, OCI) sources, as neither Arch
-- nor Rocky builds them.

metadata({
	name = "erofs-utils",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Tools to make, check, inspect and mount EROFS images",
	website = "https://erofs.docs.kernel.org/",
	git = "https://git.kernel.org/pub/scm/linux/kernel/git/xiang/erofs-utils.git",
	-- As Rocky Linux, and the MIT parts 1.9 added.
	license = "GPL-2.0-only AND GPL-2.0-or-later AND (GPL-2.0-only OR Apache-2.0) AND (GPL-2.0-or-later OR Apache-2.0) AND (GPL-2.0-only OR BSD-2-Clause) AND (GPL-2.0-or-later OR BSD-2-Clause) AND MIT AND Unlicense",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gao Xiang and the EROFS developers",
		website = "https://erofs.docs.kernel.org/",
	},
	sub_packages = { "main", "fuse" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dump.erofs", "fsck.erofs", "mkfs.erofs" },
		fuse = { "erofsfuse" },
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
			commands = { "mkfs.erofs" },
			hints = { dnf = "erofs-utils", pacman = "erofs-utils", apt = "erofs-utils" },
		},
		fuse = {
			commands = { "erofsfuse" },
			hints = { dnf = "erofs-fuse", pacman = "erofsfuse", apt = "erofsfuse" },
		},
	},
	tags = { "c", "cli", "filesystem", "erofs" },
	sources = {
		{
			-- The project's GitHub mirror has the same file; kernel.org
			-- often sends CI an empty one.
			url = {
				"https://github.com/erofs/erofs-utils/archive/v" .. version .. "/erofs-utils-" .. version .. ".tar.gz",
				"https://git.kernel.org/pub/scm/linux/kernel/git/xiang/erofs-utils.git/snapshot/erofs-utils-" .. version .. ".tar.gz",
			},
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
					"zoi:@core/libdeflate",
					"zoi:@core/libtool",
					"zoi:@core/lz4",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/util-linux",
					"zoi:@core/xxhash",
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
					"zoi:@core/glibc",
					"zoi:@core/libdeflate",
					"zoi:@core/lz4",
					"zoi:@core/util-linux:libs",
					"zoi:@core/xxhash",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
			fuse = {
				required = {
					"zoi:@core/fuse3",
					"zoi:@core/glibc",
					"zoi:@core/libdeflate",
					"zoi:@core/lz4",
					"zoi:@core/util-linux:libs",
					"zoi:@core/xxhash",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
})

local src = "erofs-utils-" .. version

function prepare()
	once.run("prepared", function()
		-- A snapshot of the tag: the build files are generated.
		sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			# Arch Linux's largest block size.
			MAX_BLOCK_SIZE=65536 ./configure --prefix=/usr --sbindir=/usr/bin \
				--enable-multithreading --enable-fuse --enable-lz4 --enable-lzma \
				--with-uuid --with-xxhash --with-zlib --with-libzstd \
				--with-libdeflate --without-selinux --without-qpl
		]],
			{ SRC = src }
		)
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	autotools.install(src)
	local fuse = { "usr/bin/erofsfuse", "usr/share/man/man1/erofsfuse.1" }
	if sub == "fuse" then
		files.keep(fuse)
	else
		files.remove(fuse)
		sh.run(
			[[install -Dm644 "$SRC/AUTHORS" "$SRC/ChangeLog" "$SRC/README" -t "$ROOT/usr/share/doc/erofs-utils"]],
			{ SRC = src }
		)
	end
	zlicense(src .. "/LICENSES/GPL-2.0")
	zlicense(src .. "/LICENSES/MIT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "fuse" then
		sh.run([["$ROOT/usr/bin/erofsfuse" --help 2>&1 | grep -qi usage]])
		return true
	end
	-- Upstream's checks (as Arch Linux), then an image is made of a
	-- directory with each compressor, checked and listed.
	autotools.check(src)
	sh.run([[
		dir="$(mktemp -d)"
		mkdir -p "$dir/tree/sub"
		seq 1 50000 > "$dir/tree/numbers"
		ln -s numbers "$dir/tree/link"
		echo parlex > "$dir/tree/sub/file"
		for comp in lz4hc lzma deflate zstd; do
			"$ROOT/usr/bin/mkfs.erofs" -z"$comp" "$dir/image-$comp" "$dir/tree"
			"$ROOT/usr/bin/fsck.erofs" --extract="$dir/out-$comp" "$dir/image-$comp"
			cmp "$dir/tree/numbers" "$dir/out-$comp/numbers"
			test "$(cat "$dir/out-$comp/sub/file")" = parlex
		done
		"$ROOT/usr/bin/dump.erofs" "$dir/image-zstd" | grep -qi 'filesystem'
		readelf -d "$ROOT/usr/bin/mkfs.erofs" | grep -q 'NEEDED.*libdeflate'
		rm -rf "$dir"
	]])
	return true
end
