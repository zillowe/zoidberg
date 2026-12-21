local version = ZOI.VERSION or "1.15"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"4a2ff92df8a49e1bbcbf65c3a70434660ad02f084d1b453f7dcaa8ee84f248cc4bb06f62bd8e57fea1e05ba1275c7c584ce97a58856e4ca6105f6417c8efbc3c"
-- Release signing key (Jim Meyering), listed in the GNU keyring.
local signing_key = "155D3FC500C834486D1EEA677FD9FCCB000BEEEE"

-- As Arch Linux builds it, with upstream's test suite. Rocky Linux's CVE
-- patches for 1.13 (CVE-2026-41991, CVE-2026-41992) are upstream in 1.15.

metadata({
	name = "gzip",
	repo = "core",
	version = version,
	revision = "7",
	debug = { sub_package = true },
	description = "GNU compression utility",
	website = "https://www.gnu.org/software/gzip/",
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
	bins = {
		"gunzip",
		"gzexe",
		"gzip",
		"uncompress",
		"zcat",
		"zcmp",
		"zdiff",
		"zegrep",
		"zfgrep",
		"zforce",
		"zgrep",
		"zmore",
		"znew",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gzip" },
		hints = { dnf = "gzip", pacman = "gzip" },
	},
	tags = { "c", "cli", "compression" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/gzip/gzip-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/gzip/gzip-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/gzip/gzip-" .. version .. ".tar.xz",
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

local src = "gzip-" .. version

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
	-- Upstream's test suite, as Arch Linux runs it; then the staged gzip
	-- and its scripts: a round trip, an integrity check that catches a
	-- corrupted file, zcat and zgrep.
	autotools.check(src)
	sh.run([[
		export PATH="$ROOT/usr/bin:$PATH"
		gzip --version | grep -qF "gzip $VER"
		w="$(mktemp -d "$PWD/gzip-test.XXXXXX")"
		cd "$w"
		seq 1 20000 > data
		cp data orig
		gzip -9 data
		test ! -e data
		gzip -t data.gz
		test "$(zcat data.gz | wc -l)" = 20000
		zgrep -qx 12345 data.gz
		gunzip data.gz
		cmp data orig
		gzip -c orig > bad.gz
		printf 'X' | dd of=bad.gz bs=1 seek=100 conv=notrunc 2>/dev/null
		if gzip -t bad.gz 2>/dev/null; then exit 1; fi
		cd - >/dev/null
		rm -rf "$w"
	]], { VER = version })
	return true
end
