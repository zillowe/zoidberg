local version = ZOI.VERSION or "3.02"
local sha512 = "dc80d8a9a582423e62703da3cc3f37ee57735939b975faa8a72d061a8b596f763d206c7cc3e48c32d2ad726f38e430dc3b85cffd0c3b32e71e20ad9cc24f4804"
-- NASM releases are not signed. The hash matches Arch Linux's PKGBUILD and
-- Gentoo's Manifest.

metadata({
	name = "nasm",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "80x86 assembler designed for portability and modularity",
	website = "https://www.nasm.us",
	git = "https://github.com/netwide-assembler/nasm",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The NASM developers",
		website = "https://github.com/netwide-assembler/nasm",
	},
	bins = { "nasm", "ndisasm" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "nasm" },
		hints = { dnf = "nasm", pacman = "nasm" },
	},
	tags = { "c", "cli", "assembler" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/xmlto",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/zlib",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "nasm-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://www.nasm.us/pub/nasm/releasebuilds/$VER/nasm-$VER.tar.xz" -o "nasm-$VER.tar.xz"
		echo "$SHA512  nasm-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	cmd(
		[[
		tar -xf "nasm-$VER.tar.xz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		# As Arch Linux, without the HTML/PDF manual (it needs fonts and
		# Ghostscript); the man pages are built.
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$TOP"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("nasm-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/nasm" -v | grep -F "$VER"
	]],
		opts
	)
	return true
end
