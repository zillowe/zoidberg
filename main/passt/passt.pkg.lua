local version = ZOI.VERSION or "2026_12_23.4f22a85"
-- Upstream tags releases <date>.<commit> and publishes them as cgit
-- snapshots (unsigned). The hash of the zstd snapshot matches Arch Linux's
-- PKGBUILD (sha512).
local sha512 =
	"38318a7b7376a905c0256cf08869626dfb9a024bbdd6d06c120510842ed183d3d7e5798e13a418727ffcf9a00b28e941437df29c231d82c6225e8feea2bc4fd9"

-- passt and pasta, user-mode networking for virtual machines (passt) and
-- network namespaces (pasta), as Arch Linux builds them: passt, pasta,
-- passt-repair and pesto, with the AVX2 variants on x86_64 (upstream's
-- Makefile picks them from the compiler's target, so other architectures
-- build without them). Rootless podman connects its containers with pasta.
-- Parlex confines them with upstream's AppArmor profiles (as Debian
-- installs them); the SELinux policy is left out, so with
-- SELinux they run in the domain of what starts them.

metadata({
	name = "passt",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Plug A Simple Socket Transport",
	website = "https://passt.top/",
	git = "https://passt.top/passt",
	license = "GPL-2.0-or-later AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Stefano Brivio, Red Hat and the passt contributors",
		website = "https://passt.top/",
	},
	bins = { "passt", "pasta", "passt-repair", "pesto" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "passt", "pasta" },
		hints = { dnf = "passt", pacman = "passt", apt = "passt" },
	},
	tags = { "c", "networking", "containers", "virtualization" },
	sources = {
		{
			url = "https://passt.top/passt/snapshot/passt-" .. version .. ".tar.zst",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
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
		optional = {
			"zoi:@core/apparmor: confines passt and pasta with the installed profiles",
		},
	},
})

local src = "passt-" .. version
-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { SRC = src, VER = version } }

function build()
	cmd([[make -C "$SRC" VERSION="$VER"]], opts)
end

function package()
	cmd(
		[[
		make -C "$SRC" DESTDIR="$ROOT/" prefix=/usr install
		cd "$SRC/contrib/apparmor"
		install -Dm644 -t "$ROOT/etc/apparmor.d" usr.bin.passt usr.bin.pasta usr.bin.passt-repair usr.bin.pesto
		install -Dm644 -t "$ROOT/etc/apparmor.d/abstractions" abstractions/passt abstractions/pasta
	]],
		opts
	)
	zlicense(src .. "/LICENSES/BSD-3-Clause.txt")
	zlicense(src .. "/LICENSES/GPL-2.0-or-later.txt")
end

function test()
	-- Upstream's tests boot virtual machines (qemu and guest images), and
	-- pasta needs a host network to copy, which a build sandbox lacks; the
	-- staged programs report their version and the profiles are in place.
	cmd(
		[[
		b="$ROOT/usr/bin"
		"$b/passt" --version | grep -qF "$VER"
		"$b/pasta" --version | grep -qF "$VER"
		test -x "$b/passt-repair"
		test -x "$b/pesto"
		test -f "$ROOT/etc/apparmor.d/usr.bin.pasta"
		test -f "$ROOT/etc/apparmor.d/abstractions/passt"
	]],
		opts
	)
	return true
end
