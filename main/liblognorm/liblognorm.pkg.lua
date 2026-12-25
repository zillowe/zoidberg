local version = ZOI.VERSION or "2.1.1"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's release tarball, unsigned. The sha512 matches Fedora's sources
-- and Alpine Linux's APKBUILD, the sha256 is the one published with the
-- release.
local sha512 =
	"ea020452a74fdc50066b26a139d0ba823d9bd1497bdb3f9c21870bd3ccecce9bbcb81aa90055ab8d866671a394a732a6d067ed404ae6d45df1fc172ed0636985"
local sha256 = "8cb7e97d96d86f37e29fc5b731afde2e9b26f6f407b74352ffea3ee2148be829"

-- Turns log lines into fields by rules, for rsyslog's mmnormalize module,
-- with lognormalizer to try rules out. With regular expressions, as Fedora
-- and Alpine Linux. Upstream's tests run.

metadata({
	name = "liblognorm",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library that turns log lines into fields",
	website = "https://www.liblognorm.com/",
	git = "https://github.com/rsyslog/liblognorm",
	license = "LGPL-2.1-or-later AND Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rainer Gerhards, Adiscon GmbH",
		website = "https://www.rsyslog.com/",
	},
	bins = { "lognormalizer" },
	provides = { "liblognorm.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "liblognorm.so.5" },
		hints = { dnf = "liblognorm", apt = "liblognorm5" },
	},
	tags = { "c", "library", "logging" },
	sources = {
		{
			url = "https://github.com/rsyslog/liblognorm/releases/download/v"
				.. version
				.. "/liblognorm-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sha256 = sha256,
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
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@main/libestr",
					"zoi:@main/libfastjson",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/pcre2",
			"zoi:@main/libestr",
			"zoi:@main/libfastjson",
		},
	},
})

local src = "liblognorm-" .. version

function build()
	-- The static library stays in the build: a test links it.
	autotools.configure(src, { "--enable-regexp" })
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[rm "$ROOT"/usr/lib/liblognorm.a "$ROOT"/usr/lib/liblognorm.la]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.ASL20")
end

function test()
	-- As Alpine Linux: that test forgets PCRE2.
	autotools.check(src, { "LIBS=-lpcre2-8" })
	sh.run([[
		test -e "$ROOT/usr/lib/liblognorm.so.5"
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		printf 'version=2\nrule=:from %%ip:ipv4%% port %%port:number%%\n' > zoi.rulebase
		echo 'from 192.0.2.1 port 22' | "$ROOT/usr/bin/lognormalizer" -r zoi.rulebase | grep -qF '192.0.2.1'
	]])
	return true
end
