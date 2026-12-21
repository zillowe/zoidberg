local version = ZOI.VERSION or "1.6.3"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- The sha256 matches Arch Linux's sha256sums.
local sha512 =
	"1a737132bd912cb527e7f2fcbe70ffff8ccc8604a0ffdecff87ba2a16aeeefd800f5792aeffdbe79be6daa35cedb1c60e41002ca4aabb5370a460028191b76c4"
-- Upstream signs releases (1.6.3 with Jacob Bachmeyer's 2021 release key,
-- D231B45ECB0B7BD8F6E7A682CE9D6843AABACC90, listed by Arch Linux), but the
-- key is only bound with SHA-1 self-signatures, which Zoi's verifier
-- rejects. gpg verified the signature when this hash was recorded; the
-- pinned hash is the trust anchor.

-- As Arch Linux and Rocky Linux build it, with Fedora's two patches
-- (patches/; Rocky Linux 10 has the first):
--   rhbz460153: the testsuite directory is detected from both its source
--   and build paths, and each test file's error and warning counts start
--   at zero;
--   tcl9: upstream's fixes for Tcl 9 (core/tcl): lib/utils.exp's diff
--   opened files with an encoding Tcl 9 no longer has, ~/.dejagnurc was
--   found by tilde expansion, which Tcl 9 dropped, and runtest now runs
--   in the C locale.
-- Upstream's whole test suite runs and passes. Rocky Linux and Fedora
-- pass --ignore pr48155.exp stats.exp to it, but unquoted, so runtest
-- takes stats.exp as the one test to run; both pass here.

metadata({
	name = "dejagnu",
	repo = "core",
	version = version,
	revision = "1",
	description = "Framework for testing other programs",
	website = "https://www.gnu.org/software/dejagnu/",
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
	bins = { "dejagnu", "runtest" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "runtest" },
		hints = { dnf = "dejagnu", pacman = "dejagnu", apt = "dejagnu" },
	},
	tags = { "tcl", "testing", "build-tool" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/dejagnu/dejagnu-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/dejagnu/dejagnu-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/dejagnu/dejagnu-" .. version .. ".tar.gz",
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
					"zoi:@core/expect",
					-- the test suite builds C and C++ programs
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/expect",
		},
	},
})

local src = "dejagnu-" .. version

function prepare()
	sh.run(
		[[
		cd "$SRC"
		patch -Np1 -i "$PKGLUADIR/patches/rhbz460153.patch"
		patch -Np1 -i "$PKGLUADIR/patches/tcl9.patch"
	]],
		{ SRC = src }
	)
end

function build()
	-- Out of the source tree, as Arch Linux.
	sh.run([[mkdir -p build && cd build && "../$SRC/configure" --prefix=/usr]], { SRC = src })
	autotools.make("build")
end

function package()
	autotools.install("build")
	-- As Rocky Linux: the info tools keep the directory file, and
	-- runtest.exp is read by runtest, not run.
	sh.run([[
		rm -f "$ROOT/usr/share/info/dir"
		chmod a-x "$ROOT/usr/share/dejagnu/runtest.exp"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite (the launcher, libdejagnu, report-card and
	-- runtest tests). make check skips the suite, with only a warning, when runtest cannot
	-- start (expect missing or broken): it is started first, so that
	-- fails instead.
	sh.run([["$SRC/runtest" --version]], { SRC = src })
	autotools.check("build")
	-- Then the staged runtest runs a small tool's tests and reports them.
	sh.run(
		[[
		w="$(mktemp -d "$PWD/dejagnu-test.XXXXXX")"
		mkdir -p "$w/testsuite/zoi.t"
		cat > "$w/testsuite/zoi.t/sum.exp" <<'EXP'
set result [exec expr 2 + 2]
if { $result == 4 } { pass "sum" } else { fail "sum" }
EXP
		cd "$w"
		"$ROOT/usr/bin/runtest" --tool zoi --srcdir testsuite > runtest.out 2>&1 || {
			cat runtest.out zoi.log 2>/dev/null
			exit 1
		}
		test "$(awk '/^# of expected passes/ { print $NF }' zoi.sum)" = 1
		"$ROOT/usr/bin/runtest" --version | grep -F "$VER"
		cd - >/dev/null
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
