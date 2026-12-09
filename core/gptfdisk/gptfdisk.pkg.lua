local version = ZOI.VERSION or "1.0.10"
-- The release tarball. Upstream does not sign it; the hash matches
-- Gentoo's Manifest (sys-apps/gptfdisk).
local sha512 = "76764e176cd92470648a1d7a8d2570ebc41005204e73b0f2dd5a7aff2fc1981d3bec61a3bd68b855cc3474bcb7cf49c1cb2ea25843d4e7945bef7648d548383d"

metadata({
	name = "gptfdisk",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A text-mode partitioning tool that works on GUID Partition Table (GPT) disks",
	website = "https://www.rodsbooks.com/gdisk/",
	git = "https://sourceforge.net/p/gptfdisk/code",
	-- As Fedora: the sources are distributed "under the terms of the GNU
	-- GPL version 2" (COPYING).
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Roderick W. Smith",
		website = "https://www.rodsbooks.com/gdisk/",
	},
	bins = { "cgdisk", "fixparts", "gdisk", "sgdisk" },
	-- As Arch Linux, which ships it as gptfdisk providing gdisk.
	provides = { "gdisk" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "sgdisk" },
		hints = { dnf = "gdisk", pacman = "gptfdisk" },
	},
	tags = { "c++", "cli", "partitioning", "gpt", "disk" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/popt",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
			"zoi:@core/popt",
			"zoi:@core/util-linux:libs",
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
				"https://downloads.sourceforge.net/project/gptfdisk/gptfdisk/$VER" \
				"https://sourceforge.net/projects/gptfdisk/files/gptfdisk/$VER"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "gptfdisk-$VER.tar.gz"
		echo "$SHA512  gptfdisk-$VER.tar.gz" | sha512sum -c -
		tar -xf "gptfdisk-$VER.tar.gz"
		# As Arch Linux: ncurses' headers are in /usr/include, not in an
		# ncursesw subdirectory.
		# https://sourceforge.net/p/gptfdisk/discussion/939590/thread/bc29ca06f8/
		sed -i '/^#include /s:ncursesw/::' "gptfdisk-$VER/gptcurses.cc"
	]],
		opts
	)
end

function build()
	cmd([[make -C "gptfdisk-$VER"]], opts)
end

function package()
	-- As Arch Linux's PKGBUILD (upstream has no install target).
	cmd(
		[[
		cd "gptfdisk-$VER"
		install -d "$ROOT"/usr/bin "$ROOT"/usr/share/man/man8 "$ROOT"/usr/share/doc/gdisk
		install -t "$ROOT/usr/bin" gdisk cgdisk sgdisk fixparts
		install -m644 -t "$ROOT/usr/share/man/man8" gdisk.8 cgdisk.8 sgdisk.8 fixparts.8
		install -m644 -t "$ROOT/usr/share/doc/gdisk" README NEWS
	]],
		opts
	)

	zlicense("gptfdisk-" .. version .. "/COPYING")
end

function test()
	-- Upstream's test suite (as Arch Linux's check()): it partitions disk
	-- image files with gdisk and sgdisk.
	cmd(
		[[
		make -C "gptfdisk-$VER" test
		"$ROOT/usr/bin/sgdisk" --version
	]],
		opts
	)
	return true
end
