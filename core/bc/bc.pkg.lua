local version = ZOI.VERSION or "1.08.2"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's sha512sums.
local sha512 =
	"0876a4c5bfc23da79479519c6a8e03ac9f59ae54077eb71ffdcc6ddaccb76c4b7595b088e89e6ad82d833c072eeff5b378178084276584813c00eedace4c6f8c"
-- Release signing key (Ken Pizzini), as listed by Arch Linux.
local signing_key = "325B54E4653F935A25CF32BDA186278D426A38E9"

-- As Arch Linux builds it, with its check. Two of Rocky Linux's patches
-- (patches/): bc with readline echoes the empty lines readline does not
-- print without a prompt, and the manuals give the scale of a product.
-- Rocky's third patch, clamping dc's digits to the input base, changes
-- dc's results and is not taken (Arch does not either).

metadata({
	name = "bc",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "An arbitrary precision calculator language",
	website = "https://www.gnu.org/software/bc/",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "bc", "dc" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "bc" },
		hints = { dnf = "bc", pacman = "bc" },
	},
	tags = { "c", "cli", "calculator" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/bc/bc-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/bc/bc-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/bc/bc-" .. version .. ".tar.gz",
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
					-- The build edits generated sources with ed.
					"zoi:@core/ed",
					-- The scanner is made again from the patched scan.l.
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/readline",
					-- The info manuals are always made again: they include
					-- a file configure writes.
					"zoi:@core/texinfo",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/readline",
		},
	},
})

local src = "bc-" .. version

function prepare()
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/bc-1.07.1-readline-echo-empty.patch"
		patch -Np1 -i "$PKGLUADIR/patches/bc-1.06.95-doc.patch"
	]],
		{ SRC = src }
	)
end

function build()
	-- Arch Linux's options, and its serial make: the math library's
	-- header (libmath.h) is made by the bc being built, which parallel
	-- jobs can use before it is linked.
	autotools.configure(src, {
		"--mandir=/usr/share/man",
		"--infodir=/usr/share/info",
		"--with-readline",
	})
	-- configure leaves readline out, without failing, when it cannot find
	-- it: bc would then have no line editing or history.
	sh.run([[grep -q '^#define READLINE 1' "$SRC/config.h"]], { SRC = src })
	autotools.make(src, { "-j1" })
end

function package()
	autotools.install(src)
	-- As Rocky Linux: the info tools keep the directory file.
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's check of the math library (as Arch Linux runs it): each
	-- function at several scales against the same at a higher scale,
	-- truncated. It prints its failures instead of failing; a few are
	-- expected, results off by one in their last digit (0.5% of e(x) at
	-- scale 10, for one), so the check fails at 1% for any of its 36 runs.
	-- Then the staged bc and dc.
	sh.run(
		[[
		cd "$SRC"
		echo quit | ./bc/bc -l Test/checklib.b > checklib.log
		cat checklib.log
		test "$(grep -c '^Total tests:' checklib.log)" -eq 36
		awk '/^Percent failed:/ { if ($3 + 0 >= 1) bad = 1 } END { exit bad }' checklib.log

		bc="$ROOT/usr/bin/bc"
		"$bc" --version | grep -F "bc $VER"
		test "$(echo '2^64' | "$bc")" = 18446744073709551616
		test "$(echo 'scale=10; 4*a(1)' | "$bc" -l)" = 3.1415926532
		test "$(echo '16o 255p' | "$ROOT/usr/bin/dc")" = FF
		test "$(echo '2 3 ^ 4 * p' | "$ROOT/usr/bin/dc")" = 32
	]],
		{ SRC = src, VER = version }
	)
	return true
end
