local version = ZOI.VERSION or "1.30"
-- The hash matches Gentoo's Manifest and Arch Linux's PKGBUILD (sha512).
local sha512 = "b542ca20da2c0e9a87803b06db13026e036976f9cba18b94332fa8b97b2ac7062b0117dce768ab9c27094511911864d942b0490cfc13a32656cb405c74996227"
-- Upstream signs releases (Antonio Diaz Diaz,
-- 1D41C14B272A2219A739FA4F8FE99503132D7742, listed by Arch Linux), but with
-- a DSA-1024 key, which Zoi's verifier (Sequoia's standard policy) rejects.
-- The pinned hash is the trust anchor.

metadata({
	name = "ddrescue",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GNU data recovery tool",
	website = "https://www.gnu.org/software/ddrescue/ddrescue.html",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Antonio Diaz Diaz",
		website = "https://www.gnu.org/software/ddrescue/",
	},
	bins = { "ddrescue", "ddrescuelog" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "ddrescue" },
		hints = { dnf = "ddrescue", pacman = "ddrescue" },
	},
	tags = { "cpp", "cli", "storage", "recovery" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/lzip",
					"zoi:@core/make",
					"zoi:@core/tar",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://ftpmirror.gnu.org/gnu/ddrescue" \
				"https://mirrors.kernel.org/gnu/ddrescue" \
				"https://ftp.gnu.org/gnu/ddrescue"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "ddrescue-$VER.tar.lz"
		echo "$SHA512  ddrescue-$VER.tar.lz" | sha512sum -c -
		tar --lzip -xf "ddrescue-$VER.tar.lz"
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD: the hand-written configure script only
	-- takes the compiler flags as arguments.
	cmd(
		[[
		cd "ddrescue-$VER"
		./configure --prefix=/usr \
			CPPFLAGS="${CPPFLAGS:-}" \
			CXXFLAGS="${CXXFLAGS:--O2}" \
			LDFLAGS="${LDFLAGS:-}"
		make
		make check
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "ddrescue-$VER" DESTDIR="$ROOT" install install-man
		rm -f "$ROOT/usr/share/info/dir"
	]],
		opts
	)

	local src = "ddrescue-" .. version
	zlicense(src .. "/COPYING")
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/ddrescue" --version | grep -F "$VER"
		"$ROOT/usr/bin/ddrescuelog" --version
		# Rescue a small file and check the copy.
		head -c 65536 /dev/urandom > in.bin
		"$ROOT/usr/bin/ddrescue" -q in.bin out.bin map.txt
		cmp in.bin out.bin
		rm -f in.bin out.bin map.txt
	]],
		opts
	)
	return true
end
