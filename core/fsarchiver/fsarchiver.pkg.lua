local version = ZOI.VERSION or "0.8.9"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream publishes the release tarball without a signature. The hash
-- matches Gentoo's Manifest (sha512).
local sha512 =
	"bd491f3a60a7129ec78a3aa46f78944124a5809671c75b88f2a5d980331729a97af360522ad8fca645ee56956889f4a1cb607635e7d8936da02a708fb7fd4c2f"

-- As Arch Linux builds it: every compression and encryption (libgcrypt),
-- which configure enables by default. Upstream has no test suite. Rocky
-- Linux does not ship fsarchiver.

metadata({
	name = "fsarchiver",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Safe and flexible file-system backup and deployment tool",
	website = "https://www.fsarchiver.org/",
	git = "https://github.com/fdupoux/fsarchiver",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Francois Dupoux",
		website = "https://www.fsarchiver.org/",
	},
	bins = { "fsarchiver" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "fsarchiver" },
		hints = { dnf = "fsarchiver", pacman = "fsarchiver" },
	},
	tags = { "c", "cli", "backup", "filesystem" },
	sources = {
		{
			url = "https://github.com/fdupoux/fsarchiver/releases/download/" .. version .. "/fsarchiver-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/e2fsprogs",
					"zoi:@core/gcc",
					"zoi:@core/libgcrypt",
					"zoi:@core/libgpg-error",
					"zoi:@core/lz4",
					"zoi:@core/lzo",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/util-linux",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bzip2",
			"zoi:@core/e2fsprogs",
			"zoi:@core/glibc",
			"zoi:@core/libgcrypt",
			"zoi:@core/libgpg-error",
			"zoi:@core/lz4",
			"zoi:@core/lzo",
			"zoi:@core/util-linux:libs",
			"zoi:@core/xz",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

local src = "fsarchiver-" .. version

function build()
	autotools.configure(src, { "--sbindir=/usr/bin" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[test ! -e "$ROOT/usr/sbin"]])
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README")
	zdoc(src .. "/NEWS")
end

function test()
	-- Every command that writes an archive needs root (fsarchiver checks):
	-- the staged program's version, that it lists its commands, and that it
	-- refuses archinfo on a file that is not an archive.
	sh.run(
		[[
		f="$ROOT/usr/bin/fsarchiver"
		"$f" -V 2>&1 | grep -F "$VER"
		"$f" -h 2>&1 | grep -q 'savedir'
		printf 'not an archive' > fsa-test.fsa
		if "$f" archinfo fsa-test.fsa > /dev/null 2>&1; then
			echo "fsarchiver accepted a file that is not an archive" >&2
			exit 1
		fi
		rm fsa-test.fsa
	]],
		{ VER = version }
	)
	return true
end
