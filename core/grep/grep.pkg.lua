local version = ZOI.VERSION or "3.12"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"c54b4db5a8b9afe098c088decd94977746305284d716666a60bac82b4edc0fae4acf828970b5b6fc7d58ecd549f638e17e6958f33a71fedcc7d7415b9228b161"
-- Release signing key (Jim Meyering), listed in the GNU keyring.
local signing_key = "155D3FC500C834486D1EEA677FD9FCCB000BEEEE"

-- As Arch Linux builds it (Perl regular expressions through PCRE2), with
-- upstream's test suite, from the release tarball, whose translations Arch
-- takes from it too. Arch builds the git tag plus upstream commit 2e19d07e
-- so that grep builds with LTO; Zoi's default flags have no -flto, so it is
-- not needed. Rocky Linux's patches are for 3.11 (help text alignment,
-- tests dropped for a glibc bug).

metadata({
	name = "grep",
	repo = "core",
	version = version,
	revision = "7",
	debug = { sub_package = true },
	description = "A string search utility",
	website = "https://www.gnu.org/software/grep/",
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
	bins = { "grep", "egrep", "fgrep" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "grep" },
		hints = { dnf = "grep", pacman = "grep" },
	},
	tags = { "c", "cli", "grep", "search" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/grep/grep-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/grep/grep-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/grep/grep-" .. version .. ".tar.xz",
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
					"zoi:@core/diffutils",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pcre2",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/pcre2",
		},
	},
})

local src = "grep-" .. version

function build()
	autotools.configure(src, { "--disable-gcc-warnings" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite, as Arch Linux and Rocky Linux run it; then
	-- the staged grep: fixed strings, extended and Perl expressions, and
	-- recursive search.
	autotools.check(src)
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		g="$ROOT/usr/bin/grep"
		"$g" --version | grep -qF "grep (GNU grep) $VER"
		w="$(mktemp -d "$PWD/grep-test.XXXXXX")"
		printf 'alpha 1\nbeta 22\ngamma 333\n' > "$w/a.txt"
		mkdir "$w/sub"
		printf 'beta again\n' > "$w/sub/b.txt"
		test "$("$g" -cF beta "$w/a.txt")" = 1
		test "$("$g" -oE '[0-9]{2,}' "$w/a.txt" | tr '\n' ' ')" = '22 333 '
		test "$("$g" -oP '(?<=gamma )\d+' "$w/a.txt")" = 333
		test "$("$g" -rl beta "$w" | sort | wc -l)" = 2
		rm -rf "$w"
	]], { VER = version })
	return true
end
