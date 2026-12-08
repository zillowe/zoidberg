local version = ZOI.VERSION or "1.5.8"
local sha512 = "fa290de9c9e5270eea7752418caaf6d8ac9b9291e71ea043637f78493d91bf1daa3ec23f3c4e7b584d0134b123f3ca279c02cbb44ad3027e7e7d439966512280"
-- Upstream signs releases with DSA/SHA-1 signatures, which Zoi's signature
-- policy (Sequoia's standard policy) rejects. The release tarball is pinned
-- by the hash instead, which matches Gentoo's Manifest and Fedora's sources
-- (sha512); the signature is made by Thomas Schmitt's key
-- (44BC9FD0D688EB007C4DD029E9CBDFC0ABC0A854).

metadata({
	name = "libburn",
	repo = "extra",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for reading, mastering and writing optical discs",
	website = "https://dev.lovelyhq.com/libburnia/libburn",
	git = "https://dev.lovelyhq.com/libburnia/libburn",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libburnia project",
		website = "https://dev.lovelyhq.com/libburnia",
	},
	bins = { "cdrskin" },
	provides = { "libburn.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libburn.so.4" },
		hints = { dnf = "libburn", pacman = "libburn" },
	},
	tags = { "c", "library", "optical-disc" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- Arch Linux builds from the release-$VER git tag and runs autoreconf;
	-- upstream's release tarball of that version ships the generated build
	-- system instead.
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://files.libburnia-project.org/releases/libburn-$VER.tar.gz" \
			-o "libburn-$VER.tar.gz"
		echo "$SHA512  libburn-$VER.tar.gz" | sha512sum -c -
		tar -xf "libburn-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "libburn-$VER"
		./configure \
			--prefix=/usr \
			--disable-static
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- Arch Linux packages with !emptydirs.
	cmd(
		[[
		make -C "libburn-$VER" DESTDIR="$ROOT" install
		find "$ROOT" -type d -empty -delete
	]],
		opts
	)

	zlicense("libburn-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cdrskin" -version
	]],
		{ check = true }
	)
	return true
end
