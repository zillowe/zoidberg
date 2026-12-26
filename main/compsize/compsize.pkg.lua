local version = ZOI.VERSION or "1.5"
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.5 tag (Arch Linux builds the same tag from
-- git); the hash matches Gentoo's Manifest (sha512). Upstream signs
-- nothing.
local sha512 =
	"25d6f1973e8a0a86bd857dc1e1ba99760451cf388f3bd3ede6a6ef35351ff63f100646d313010aff3de9e70b2c68866a31c4ea31d9c6df9254648cd1bd0272fa"

-- compsize reports how well files on Btrfs are compressed (disk usage
-- against uncompressed size, per compression type), through the
-- TREE_SEARCH_V2 ioctl, as Arch Linux builds it. It needs root and a
-- Btrfs filesystem to run.

metadata({
	name = "compsize",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Calculate compression ratio of a set of files on Btrfs",
	website = "https://github.com/kilobyte/compsize",
	git = "https://github.com/kilobyte/compsize",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Adam Borowski",
		website = "https://github.com/kilobyte/compsize",
	},
	bins = { "compsize" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "compsize" },
		hints = { dnf = "compsize", pacman = "compsize", apt = "btrfs-compsize" },
	},
	tags = { "c", "cli", "btrfs", "filesystem" },
	sources = {
		{
			url = "https://github.com/kilobyte/compsize/archive/v" .. version .. ".tar.gz",
			name = "compsize-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The Btrfs ioctl and tree headers.
					"zoi:@core/btrfs-progs",
					"zoi:@core/gcc",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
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

local src = "compsize-" .. version

function prepare()
	-- As Fedora: use the bundled kerncompat.h, for btrfs-progs dropped from
	-- its own what the radix tree needs (upstream's pull request 54).
	sh.run(
		[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-fix-build-with-btrfs-progs-6.10.1.patch"]],
		{ SRC = src }
	)
end

function build()
	sh.run([[make -C "$SRC" -j"$(nproc)"]], { SRC = src })
end

function package()
	sh.run(
		[[
		install -d "$ROOT/usr/share/man/man8"
		make -C "$SRC" install PREFIX="$ROOT/usr"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream has no tests, and running it needs root on Btrfs: the
	-- staged program refuses a non-Btrfs path with its usage error.
	sh.run([[
		C="$ROOT/usr/bin/compsize"
		test -x "$C"
		out="$("$C" 2>&1 || true)"
		printf '%s\n' "$out" | grep -qi 'usage'
		ls "$ROOT"/usr/share/man/man8/compsize.8* >/dev/null
	]])
	return true
end
