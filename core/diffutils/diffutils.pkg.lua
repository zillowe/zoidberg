local version = ZOI.VERSION or "3.12"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"10b17cf1dcdfa9ca0e5db91d62c4a079ebe9fd7eafa3aaebd4eb7e6206e4d753f348496622aa281e1bd7f7fcde65ce4a886dcc4acbb59332ef980f224197b4e4"
-- Release signing key (Jim Meyering), listed in the GNU keyring.
local signing_key = "155D3FC500C834486D1EEA677FD9FCCB000BEEEE"

-- As Arch Linux builds it (from the release tarball, which carries the
-- translations Arch adds by hand), with upstream's test suite. Rocky
-- Linux's patches are for 3.10: its i18n patch (multibyte handling in
-- diff's options) is Red Hat's own, its fixes are upstream by 3.12.

metadata({
	name = "diffutils",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Utility programs used for creating patch files",
	website = "https://www.gnu.org/software/diffutils",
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
	bins = { "cmp", "diff", "diff3", "sdiff" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "diff" },
		hints = { dnf = "diffutils", pacman = "diffutils" },
	},
	tags = { "c", "cli", "diff" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/diffutils/diffutils-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/diffutils/diffutils-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/diffutils/diffutils-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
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
					"zoi:@core/tar",
					"zoi:@core/xz",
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

local src = "diffutils-" .. version

function build()
	-- No -Werror for the gnulib code (as Arch Linux).
	autotools.configure(src, { "--disable-gcc-warnings" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it; then the staged diff,
	-- cmp, sdiff and diff3 on small files.
	autotools.check(src)
	sh.run(
		[[
		b="$ROOT/usr/bin"
		"$b/diff" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/diffutils-test.XXXXXX")"
		cd "$w"
		printf 'a\nb\nc\nd\ne\n' > one
		printf 'a\nB\nc\nd\ne\n' > two
		printf 'a\nb\nc\nd\nE\n' > three
		status=0
		"$b/diff" -u one two > patch || status=$?
		test "$status" = 1
		grep -qx -- '-b' patch && grep -qx '+B' patch
		"$b/diff" -q one one
		if "$b/cmp" -s one two; then exit 1; fi
		"$b/cmp" one one
		"$b/diff3" -m two one three > merged
		test "$(cat merged)" = "$(printf 'a\nB\nc\nd\nE')"
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
