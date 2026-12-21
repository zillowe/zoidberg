local version = ZOI.VERSION or "7.1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The original release tarball (upstream's site is gone; Arch Linux uses
-- the BLFS mirror, Alpine Linux its own archive). The hash is Alpine
-- Linux's APKBUILD sha512 for the same file. There is no signature.
local sha512 =
	"938f9ec5597158af275c7bf63002696ba362f6f22a219108c6a1df28792f0485046a7af5ce57e41695aaaa0d69543bd66cbbeb4415df5c0e0a902a3f1d278a31"

-- dvd+rw-tools, the DVD and Blu-ray recording tools (growisofs, which K3b
-- drives, and dvd+rw-format, dvd+rw-mediainfo, dvd+rw-booktype,
-- dvd-ram-control), as Arch Linux builds them, with Arch's twelve patches
-- (patches/, from Fedora; the copies match Arch Linux's b2sums): exit
-- status, glibc, drive reload and timeout, wide character, dual layer,
-- short last block, formatting and Blu-ray pseudo-overwrite fixes, and
-- manual layer break setup. growisofs runs mkisofs from @core/cdrtools.
-- Upstream has no tests; test() runs the staged programs.

metadata({
	name = "dvd+rw-tools",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Tools to master DVD media",
	website = "https://web.archive.org/web/20250512175714/https://fy.chalmers.se/~appro/linux/DVD+RW/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andy Polyakov",
		website = "https://web.archive.org/web/20250512175714/https://fy.chalmers.se/~appro/linux/DVD+RW/",
	},
	bins = { "dvd+rw-booktype", "dvd+rw-format", "dvd+rw-mediainfo", "dvd-ram-control", "growisofs" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "growisofs", "dvd+rw-format" },
		hints = { dnf = "dvd+rw-tools", pacman = "dvd+rw-tools", apt = "growisofs" },
	},
	tags = { "dvd", "blu-ray", "cd-burning", "cli" },
	sources = {
		{
			url = {
				"https://ftp2.osuosl.org/pub/blfs/conglomeration/dvd+rw-tools/dvd+rw-tools-" .. version .. ".tar.gz",
				"https://dev.alpinelinux.org/archive/dvd+rw-tools/dvd+rw-tools-" .. version .. ".tar.gz",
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
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/cdrtools",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

local src = "dvd+rw-tools-" .. version
-- Arch Linux's patches, in its order, with the -p level it applies each at.
local patches = {
	{ "dvd+rw-tools-7.0-wexit.patch", 1 },
	{ "dvd+rw-tools-7.0-glibc2.6.90.patch", 1 },
	{ "dvd+rw-tools-7.0-reload.patch", 1 },
	{ "dvd+rw-tools-7.0-wctomb.patch", 0 },
	{ "dvd+rw-tools-7.0-dvddl.patch", 0 },
	{ "dvd+rw-tools-7.1-noevent.patch", 1 },
	{ "dvd+rw-tools-7.1-lastshort.patch", 1 },
	{ "dvd+rw-tools-7.1-format.patch", 1 },
	{ "dvd+rw-tools-7.1-bluray_srm+pow.patch", 1 },
	{ "dvd+rw-tools-7.1-bluray_pow_freespace.patch", 1 },
	{ "dvd+rw-tools-7.1-sysmacro-inc.patch", 1 },
	{ "dvd+rw-tools-7.1-layerbreaksetup.patch", 1 },
}

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run(
				[[patch -d "$SRC" -Np"$LEVEL" -i "$PKGLUADIR/patches/$P"]],
				{ SRC = src, P = p[1], LEVEL = tostring(p[2]) }
			)
		end
	end)
end

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC"]], { SRC = src })
	end)
end

function package()
	sh.run([[make -C "$SRC" prefix="$ROOT/usr" install]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- The staged programs, which report their usage without a device.
	sh.run([[
		for b in dvd+rw-booktype dvd+rw-format dvd+rw-mediainfo dvd-ram-control growisofs; do
			test -x "$ROOT/usr/bin/$b"
		done
		"$ROOT/usr/bin/growisofs" -version | grep -q 'growisofs by'
		test -f "$ROOT/usr/share/man/man1/growisofs.1"
	]])
	return true
end
