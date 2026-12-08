local version = ZOI.VERSION or "4.7.5"
local sha512 = "d24f1c8611dc7dcb17b81f3a34ee8c0d3484141c70ebe7c77c91c966e76cddc671e24d3f4a471ddc819c4708480cdd179168fe2bca8a09e97cebf0da9ef83b1c"
-- Upstream publishes no source tarball or signature; this is GitHub's
-- archive of the 4.7.5 tag, as Arch Linux uses it, pinned by hash. The hash
-- matches Arch Linux's PKGBUILD and Gentoo's Manifest (sha512).

metadata({
	name = "squashfs-tools",
	repo = "extra",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools for squashfs, a highly compressed read-only filesystem for Linux",
	website = "https://github.com/plougher/squashfs-tools",
	git = "https://github.com/plougher/squashfs-tools",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Phillip Lougher",
		website = "https://github.com/plougher/squashfs-tools",
	},
	bins = { "mksquashfs", "sqfscat", "sqfstar", "unsquashfs" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sqfscat" },
		hints = { dnf = "squashfs-tools", pacman = "squashfs-tools" },
	},
	tags = { "c", "cli", "filesystem", "squashfs" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/help2man",
					"zoi:@core/lz4",
					"zoi:@core/lzo",
					"zoi:@core/make",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/lz4",
			"zoi:@core/lzo",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/plougher/squashfs-tools/archive/$VER/squashfs-tools-$VER.tar.gz" \
			-o "squashfs-tools-$VER.tar.gz"
		echo "$SHA512  squashfs-tools-$VER.tar.gz" | sha512sum -c -
		tar -xf "squashfs-tools-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: every compressor and extended
	-- attributes enabled.
	cmd(
		[[
		make -j"$(nproc)" \
			GZIP_SUPPORT=1 \
			LZ4_SUPPORT=1 \
			LZMA_XZ_SUPPORT=1 \
			LZO_SUPPORT=1 \
			XATTR_SUPPORT=1 \
			XZ_SUPPORT=1 \
			ZSTD_SUPPORT=1 \
			-C "squashfs-tools-$VER/squashfs-tools"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make \
			INSTALL_PREFIX="$ROOT/usr" \
			INSTALL_MANPAGES_DIR='$(INSTALL_PREFIX)/share/man/man1' \
			install \
			-C "squashfs-tools-$VER/squashfs-tools"
		install -vDm644 "squashfs-tools-$VER/Documentation/$VER"/* -t "$ROOT/usr/share/doc/squashfs-tools/"
	]],
		opts
	)

	zlicense("squashfs-tools-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/mksquashfs" -version
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/unsquashfs" -version
	]],
		{ check = true }
	)
	return true
end
