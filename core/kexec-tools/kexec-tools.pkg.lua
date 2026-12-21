local version = ZOI.VERSION or "2.0.32"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"60f120f8e46b9fb5dcf5a5b344ee8b303878ba9f71d58a3eefa1c9f044a6a2192b285154b738970263384c6e7281a854cd48a185334c08141aa4e6cf08230654"
-- The hash matches Gentoo's Manifest (Arch Linux builds the signed git tag;
-- this is the release tarball, with its configure script).
-- kernel.org signs the uncompressed tar (kexec-tools-<v>.tar.sign, key
-- E27CD9A1F5ACC2FF4BFE7285D7CF64696A374FBE, Simon Horman), but the key is
-- only bound with SHA-1 self-signatures, which Zoi's verifier (Sequoia's
-- standard policy) rejects; the pinned hash is the trust anchor.

-- As Arch Linux builds it: compressed kernels through zlib and zstd, no
-- LZMA. Upstream has no tests (Arch runs none).

metadata({
	name = "kexec-tools",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = "https://www.kernel.org/pub/linux/utils/kernel/kexec/kexec-tools-" .. version .. ".tar.xz",
			sha512 = sha512,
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

local src = "kexec-tools-" .. version

function build()
	-- Arch Linux's options.
	autotools.configure(src, { "--sbindir=/usr/bin", "--without-lzma" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[install -Dm644 "$SRC/kexec/kexec.8" "$ROOT/usr/share/man/man8/kexec.8"]], { SRC = src })
	zlicense(src .. "/COPYING")
end

function test()
	-- Loading a kernel needs root; here the staged programs run and kexec
	-- links zlib and zstd (for compressed kernels) but not LZMA.
	sh.run(
		[[
		B="$ROOT/usr/bin"
		"$B/kexec" --version | grep -qF "$VER"
		test -x "$B/vmcore-dmesg"
		readelf -d "$B/kexec" | grep -q 'libz\.so'
		readelf -d "$B/kexec" | grep -q 'libzstd\.so'
		if readelf -d "$B/kexec" | grep -q 'liblzma'; then exit 1; fi
		test -f "$ROOT/usr/share/man/man8/kexec.8"
	]],
		{ VER = version }
	)
	return true
end
