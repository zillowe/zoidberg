local version = ZOI.VERSION or "0.19.3"
-- Upstream does not sign releases. This is the GitHub archive of the tag;
-- the hash matches Gentoo's Manifest.
local sha512 = "3b903a0b32dba039a1919925303f5eef08076c47fe91442c31ffab7fae860d3a43ceeee5bccc386e83cb64c3bd535475a20d608f247359fa0a9a5356b6e6da6a"

metadata({
	name = "patchelf",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A small utility to modify the dynamic linker and RPATH of ELF executables",
	website = "https://github.com/NixOS/patchelf",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Eelco Dolstra and the patchelf contributors",
		website = "https://github.com/NixOS/patchelf",
	},
	bins = { "patchelf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "patchelf" },
		hints = { dnf = "patchelf", pacman = "patchelf" },
	},
	tags = { "cpp", "cli", "elf" },
	sources = {
		{
			url = "https://github.com/NixOS/patchelf/archive/" .. version .. ".tar.gz",
			name = "patchelf-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "patchelf-$VER"
		autoreconf -fiv
		./configure --prefix=/usr
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "patchelf-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)
	zlicense("patchelf-" .. version .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux's check() runs them (serially); then
	-- the staged patchelf reads a copy of a program's interpreter and
	-- needed libraries, and sets and reads back a RUNPATH.
	cmd(
		[[
		make -C "patchelf-$VER/tests" -j1 check
		P="$ROOT/usr/bin/patchelf"
		"$P" --version | grep -qF "$VER"
		w="$(mktemp -d "$PWD/patchelf-test.XXXXXX")"
		cp "$P" "$w/prog"
		"$P" --print-interpreter "$w/prog" | grep -q 'ld-linux-x86-64.so.2$'
		"$P" --print-needed "$w/prog" | grep -qx 'libc.so.6'
		"$P" --set-rpath '$ORIGIN/../lib/zoi' "$w/prog"
		test "$("$P" --print-rpath "$w/prog")" = '$ORIGIN/../lib/zoi'
		"$w/prog" --version >/dev/null
		rm -rf "$w"
	]],
		opts
	)
	return true
end
