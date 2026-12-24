local version = ZOI.VERSION or "4.11.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"1b667c5363b599135ceabab6b4b5388dbee6de4e7fa301f5dfefc854473e442fbfe7dda93a28a70505c026987acd375d13169f76d18da49d29c1fb2e09c83fef"
-- Upstream signs releases (key 0CF4E8D871593224842832B888DD9E08C5DDACB9, James Youngman),
-- but the key is only bound with SHA-1 self-signatures, which Zoi's
-- verifier rejects. The signature was checked with gpg when this hash was
-- recorded; the pinned hash is the trust anchor.

-- As Arch Linux builds it: find and xargs without locate (plocate provides
-- a secure one), and upstream's test suite. Rocky Linux's patches add Red
-- Hat's own options (-xautofs) or adjust its tests and warnings.

metadata({
	name = "findutils",
	repo = "core",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "GNU utilities to locate files (find, xargs)",
	website = "https://www.gnu.org/software/findutils/",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "find", "xargs" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "find" },
		hints = { dnf = "findutils", pacman = "findutils" },
	},
	tags = { "c", "cli", "find" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/findutils/findutils-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/findutils/findutils-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/findutils/findutils-" .. version .. ".tar.xz",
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
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/libselinux",
					"zoi:@core/make",
					"zoi:@core/sed",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libselinux",
		},
	},
})

local src = "findutils-" .. version

function prepare()
	-- No locate, frcode or updatedb (as Arch Linux).
	sh.run(
		[[sed -e '/^SUBDIRS/s/locate//' -e 's/frcode locate updatedb//' -i "$SRC/Makefile.in"]],
		{ SRC = src }
	)
end

function build()
	autotools.configure(src, { "--with-selinux" })
	-- locate is not built, but the manual wants this file from its
	-- directory.
	sh.run([[make -C "$SRC/locate" dblocation.texi]], { SRC = src })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it; then the staged find
	-- and xargs on a small tree.
	autotools.check(src)
	sh.run(
		[[
		b="$ROOT/usr/bin"
		"$b/find" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/find-test.XXXXXX")"
		mkdir -p "$w/a/b"
		touch "$w/a/one.txt" "$w/a/b/two.txt" "$w/a/b/three.log"
		test "$("$b/find" "$w" -name '*.txt' | wc -l)" = 2
		test "$("$b/find" "$w" -type f -print0 | "$b/xargs" -0 -n1 basename | sort | tr '\n' ' ')" = "one.txt three.log two.txt "
		test ! -e "$b/locate"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
