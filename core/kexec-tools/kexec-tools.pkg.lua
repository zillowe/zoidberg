local version = ZOI.VERSION or "2.0.32"
local sha512 = "60f120f8e46b9fb5dcf5a5b344ee8b303878ba9f71d58a3eefa1c9f044a6a2192b285154b738970263384c6e7281a854cd48a185334c08141aa4e6cf08230654"
-- The hash matches Gentoo's Manifest (Arch Linux builds the signed git tag;
-- this is the release tarball, with its configure script).
-- kernel.org signs the uncompressed tar (kexec-tools-<v>.tar.sign, key
-- E27CD9A1F5ACC2FF4BFE7285D7CF64696A374FBE, Simon Horman), but the key is
-- only bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's
-- standard policy) rejects; the pinned hash is the trust anchor.

metadata({
	name = "kexec-tools",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Load another kernel from the currently executing Linux kernel",
	website = "https://kernel.org/pub/linux/utils/kernel/kexec/",
	git = "https://git.kernel.org/pub/scm/utils/kernel/kexec/kexec-tools.git",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The kexec-tools developers",
		website = "https://git.kernel.org/pub/scm/utils/kernel/kexec/kexec-tools.git",
	},
	bins = { "kexec", "vmcore-dmesg" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "kexec" },
		hints = { dnf = "kexec-tools", pacman = "kexec-tools" },
	},
	tags = { "c", "cli", "kernel", "boot" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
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
			"zoi:@core/glibc",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, TOP = "kexec-tools-" .. version } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "https://www.kernel.org/pub/linux/utils/kernel/kexec/kexec-tools-$VER.tar.xz" -o "kexec-tools-$VER.tar.xz"
		echo "$SHA512  kexec-tools-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	cmd(
		[[
		tar -xf "kexec-tools-$VER.tar.xz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "$TOP"
		# As Arch Linux.
		./configure --prefix=/usr --sbindir=/usr/bin --without-lzma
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
		install -D -m644 kexec/kexec.8 "$ROOT/usr/share/man/man8/kexec.8"
	]],
		opts
	)
	zlicense("kexec-tools-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/kexec" --version
	]],
		opts
	)
	return true
end
