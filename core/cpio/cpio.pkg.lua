local version = ZOI.VERSION or "2.15"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"e3c3d0344d13d540887198ee5d6209a9254ed34b87c3b3cabe6dc3ce22ef94d3f380bb60d3395eee44e4b0ec8460b957032c6251f101b4a9fbc5951a701aadff"
-- Upstream signs releases (key 325F650C4C2B6AD58807327A3602B07F55D0C732, Sergey Poznyakoff),
-- but the key is only bound with SHA-1 self-signatures, which Zoi's
-- verifier rejects. The signature was checked with gpg when this hash was
-- recorded; the pinned hash is the trust anchor.

-- As Arch Linux builds it: no rmt (tar's), upstream's C23 fix that Arch
-- cherry-picks, and upstream's test suite. Four of Rocky Linux's patches
-- (patches/): cpio exits with an error when a file is too large for the
-- archive format, device numbers over 127 are read correctly, a missing
-- file given with --pattern-file no longer crashes it, and long names are
-- split correctly in ustar archives. Rocky's SVR4 default format and ssh
-- default remote shell are not taken.

metadata({
	name = "cpio",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "A tool to copy files into or out of a cpio or tar archive",
	website = "https://www.gnu.org/software/cpio",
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
	bins = { "cpio" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cpio" },
		hints = { dnf = "cpio", pacman = "cpio" },
	},
	tags = { "c", "cli", "archive" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/cpio/cpio-" .. version .. ".tar.bz2",
				"https://mirrors.kernel.org/gnu/cpio/cpio-" .. version .. ".tar.bz2",
				"https://ftp.gnu.org/gnu/cpio/cpio-" .. version .. ".tar.bz2",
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
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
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

local src = "cpio-" .. version

local patches = {
	-- C23 conformity, upstream commit f42137f5 (after 2.15).
	"fix-c23-conformity.patch",
	"cpio-2.14-exitCode.patch",
	"cpio-2.14-dev_number.patch",
	"cpio-2.14-patternnamesigsegv.patch",
	"cpio-2.10-longnames-split.patch",
}

function prepare()
	for _, p in ipairs(patches) do
		sh.run([[cd "$SRC" && patch -Np1 -i "$PKGLUADIR/patches/$PATCH"]], { SRC = src, PATCH = p })
	end
end

function build()
	autotools.configure(src, { "--mandir=/usr/share/man", "--with-rmt=/dev/null" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		rm -f "$ROOT/usr/share/info/dir"
		find "$ROOT" -type d -empty -delete
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite, as Arch Linux and Rocky Linux run it; then
	-- the staged cpio archives a directory in the newc format and
	-- extracts it again.
	autotools.check(src)
	sh.run(
		[[
		cpio="$ROOT/usr/bin/cpio"
		"$cpio" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/cpio-test.XXXXXX")"
		mkdir -p "$w/in/sub"
		printf 'zoi\n' > "$w/in/a"
		seq 1 1000 > "$w/in/sub/b"
		(cd "$w/in" && find . | "$cpio" -o -H newc --quiet > ../a.cpio)
		mkdir "$w/out"
		(cd "$w/out" && "$cpio" -id --quiet < ../a.cpio)
		diff -r "$w/in" "$w/out"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
