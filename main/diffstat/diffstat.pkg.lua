local version = ZOI.VERSION or "1.69"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Release signing key (Thomas E. Dickey), as Arch Linux lists it.
local signing_key = "19882D92DDA4C400C22C0D56CC2AF4472167BE03"
-- Matches Fedora's sources file (sha512).
local sha512 =
	"dad3daee8730a1708270ac30a12d3eacf3128110e1f954d75e4a02abfd62a39197e2f309b6e75adbf51b2763e53cc6ec507a5c29efdcc75bf2911bcec2152b96"

metadata({
	name = "diffstat",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Shows how many lines a patch changes in each file",
	website = "https://invisible-island.net/diffstat/",
	git = "https://github.com/ThomasDickey/diffstat-snapshots",
	license = "X11",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Thomas E. Dickey",
		website = "https://invisible-island.net/",
	},
	bins = { "diffstat" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "diffstat" },
		hints = { dnf = "diffstat", pacman = "diffstat", apt = "diffstat" },
	},
	tags = { "c", "cli", "diff", "patch" },
	sources = {
		{
			url = "https://invisible-island.net/archives/diffstat/diffstat-" .. version .. ".tgz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- configure notes where bzip2, gzip and xz are.
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		-- It runs them to read compressed patches.
		optional = {
			"zoi:@core/bzip2: reads .bz2 patches",
			"zoi:@core/gzip: reads .gz patches",
			"zoi:@core/xz: reads .xz patches",
		},
	},
})

local src = "diffstat-" .. version

function build()
	autotools.configure(src, { "--mandir=/usr/share/man" })
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's cases, whose script ends well even when some fail; then the
	-- staged program, with a compressed patch.
	sh.run(
		[[
		make -C "$SRC" check > check.log 2>&1 || { cat check.log; exit 1; }
		if grep -F -A20 '?? fail' check.log; then exit 1; fi
		grep -c 'ok' check.log
		printf -- '--- a/f\n+++ b/f\n@@ -1 +1,2 @@\n-a\n+b\n+c\n' | xz > f.patch.xz
		"$ROOT/usr/bin/diffstat" f.patch.xz | tee out
		grep -qF '1 file changed, 2 insertions(+), 1 deletion(-)' out
		"$ROOT/usr/bin/diffstat" -V | grep -qF "$VER"
		test -s "$ROOT/usr/share/man/man1/diffstat.1"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
