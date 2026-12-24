local version = ZOI.VERSION or "1.0.10"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball. Upstream does not sign it; the hash matches
-- Gentoo's Manifest (sys-apps/gptfdisk).

-- As Arch Linux builds it, with upstream's tests. (Rocky Linux 10's gdisk
-- is not in its public sources; not compared.)
local sha512 =
	"76764e176cd92470648a1d7a8d2570ebc41005204e73b0f2dd5a7aff2fc1981d3bec61a3bd68b855cc3474bcb7cf49c1cb2ea25843d4e7945bef7648d548383d"

metadata({
	name = "gptfdisk",
	repo = "core",
	version = version,
	revision = "2",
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
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/project/gptfdisk/gptfdisk/" .. version .. "/gptfdisk-" .. version .. ".tar.gz",
				"https://sourceforge.net/projects/gptfdisk/files/gptfdisk/" .. version .. "/gptfdisk-" .. version .. ".tar.gz",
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

local src = "gptfdisk-" .. version

function prepare()
	-- As Arch Linux: ncurses' headers are in /usr/include, not in an
	-- ncursesw subdirectory.
	-- https://sourceforge.net/p/gptfdisk/discussion/939590/thread/bc29ca06f8/
	once.run("prepared", function()
		sh.run([[sed -i '/^#include /s:ncursesw/::' "$SRC/gptcurses.cc"]], { SRC = src })
	end)
end

function build()
	sh.run([[make -C "$SRC" -j"$(nproc)"]], { SRC = src })
end

function package()
	-- As Arch Linux's PKGBUILD (upstream has no install target).
	sh.run(
		[[
		cd "$SRC"
		install -d "$ROOT"/usr/bin "$ROOT"/usr/share/man/man8 "$ROOT"/usr/share/doc/gdisk
		install -t "$ROOT/usr/bin" gdisk cgdisk sgdisk fixparts
		install -m644 -t "$ROOT/usr/share/man/man8" gdisk.8 cgdisk.8 sgdisk.8 fixparts.8
		install -m644 -t "$ROOT/usr/share/doc/gdisk" README NEWS
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them (they partition disk image
	-- files with gdisk and sgdisk); then the staged sgdisk makes two
	-- partitions on an image, and reads them back after a backup and
	-- restore of the table.
	sh.run([[make -C "$SRC" test]], { SRC = src })
	sh.run([[
		sg="$ROOT/usr/bin/sgdisk"
		"$sg" --version
		w="$(mktemp -d "$PWD/gdisk-test.XXXXXX")"
		cd "$w"
		truncate -s 64M disk.img
		"$sg" -o -n 1:0:+16M -t 1:ef00 -c 1:esp -n 2:0:0 -t 2:8304 -c 2:root disk.img
		"$sg" -b table.bak disk.img
		"$sg" -Z disk.img
		"$sg" -l table.bak disk.img
		"$sg" -v disk.img
		"$sg" -p disk.img > p.txt
		grep -q 'EF00  esp' p.txt
		grep -q '8304  root' p.txt
		test "$("$sg" -i 2 disk.img | grep -c '4F68BCE3-E8CD-4DB1-96E7-FBCAF984B709')" = 1
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
