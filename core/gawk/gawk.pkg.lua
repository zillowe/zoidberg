local version = ZOI.VERSION or "5.4.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"2d51e9788d1e39b3b6528a5c15d14282582c6c54bcf2678d0c57936556e65da6eed903bad03c8ddbde33322af5754710ea7dcaaa451a225b6f4271f10fb810ae"
-- Upstream signs releases (key D1967C63788713177D861ED7DF597815937EC0D2, Arnold Robbins),
-- but the key is only bound with SHA-1 self-signatures, which Zoi's
-- verifier rejects. The signature was checked with gpg when this hash was
-- recorded; the pinned hash is the trust anchor.

-- As Arch Linux builds it: arbitrary precision with MPFR, readline for the
-- debugger, no libsigsegv, and upstream's test suite. Rocky Linux's
-- patches are CVE fixes backported to 5.3 (upstream since 5.4) and a
-- disabled persistent-memory test.

metadata({
	name = "gawk",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "GNU version of awk",
	website = "https://www.gnu.org/software/gawk/",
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
	bins = { "gawk", "awk" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "gawk" },
		hints = { dnf = "gawk", pacman = "gawk" },
	},
	provides = { "awk" },
	tags = { "c", "cli", "awk", "text-processing" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/gawk/gawk-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/gnu/gawk/gawk-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/gawk/gawk-" .. version .. ".tar.xz",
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
					-- the test suite's UTF-8 locales
					"zoi:@core/glibc:locales",
					"zoi:@core/gmp",
					"zoi:@core/make",
					"zoi:@core/mpfr",
					"zoi:@core/readline",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/mpfr",
			"zoi:@core/readline",
		},
	},
})

local src = "gawk-" .. version

function build()
	autotools.configure(src, { "--libexecdir=/usr/lib", "--sysconfdir=/etc", "--without-libsigsegv" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		rm -f "$ROOT/usr/share/info/dir"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it; then the staged gawk,
	-- with its arbitrary precision (-M) and a loadable extension.
	-- NEED_PMA: gawk refuses persistent memory to root, which builds run as.
	autotools.check(src, { "NEED_PMA=" })
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		g="$ROOT/usr/bin/gawk"
		"$g" --version | grep -F "GNU Awk $VER"
		"$g" --version | grep -q 'MPFR'
		test "$(printf 'a 1\nb 2\nc 3\n' | "$g" '{ s += $2 } END { print s }')" = 6
		test "$("$g" -M 'BEGIN { print 2^100 }')" = 1267650600228229401496703205376
		test "$(AWKLIBPATH="$ROOT/usr/lib/gawk" "$g" -l ordchr 'BEGIN { print ord("A") }')" = 65
	]],
		{ VER = version }
	)
	return true
end
