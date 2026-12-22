local version = ZOI.VERSION or "1.10"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- GNU's release tarball; the hash matches Arch Linux's PKGBUILD (sha512),
-- and the tarball is checked against its signature with the key Arch
-- lists (Collin Funk, GNU time's maintainer).
local sha512 =
	"f785d2cd8144276983b7f31c3eff694af898339b6f041a7abfa555d9a16fb1ba970ebf8ee84e91ea3e744f5dfa34ef6b218b200379d88c1e4dd74c0b2c8fbb8c"
local signing_key = "2371185508D1317BD578E5CC8CE6491AE30D7D75"

-- GNU time, as Arch Linux builds it: /usr/bin/time (shells' `time`
-- keyword only reports the times; this one also reports memory, page
-- faults and context switches, with -v and -f), and its Info manual.

metadata({
	name = "time",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utility for monitoring a program's use of system resources",
	website = "https://www.gnu.org/software/time/",
	git = "https://git.savannah.gnu.org/git/time.git",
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
	bins = { "time" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "time" },
		hints = { dnf = "time", pacman = "time", apt = "time" },
	},
	tags = { "c", "cli", "benchmark" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/time/time-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/time/time-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/time/time-" .. version .. ".tar.gz",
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
					"zoi:@core/texinfo",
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

local src = "time-" .. version

function build()
	autotools.configure(src, { "--infodir=/usr/share/info" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README")
end

function test()
	-- Upstream's test suite (as Arch Linux's check()), then the staged
	-- time: its version, a format with the exit status and command name,
	-- and the exit status of a failing command passed through.
	autotools.check(src)
	sh.run(
		[[
		T="$ROOT/usr/bin/time"
		"$T" --version | grep -F "$VER"
		out="$("$T" -f 'status=%x cmd=%C' true 2>&1 >/dev/null)"
		test "$out" = "status=0 cmd=true"
		set +e
		"$T" -q sh -c 'exit 3' 2>/dev/null
		rc=$?
		set -e
		test "$rc" = 3
		"$T" -v true 2>&1 | grep -q 'Maximum resident set size'
		test -f "$ROOT/usr/share/info/time.info"
	]],
		{ VER = version }
	)
	return true
end
