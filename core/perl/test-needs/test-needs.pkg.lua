local version = ZOI.VERSION or "0.002010"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"1dde33f0b161a9cb99d1add141706ae015472a16620c38c159e3ae9654d749c275c7a4a979082c2720999305bf25129e7b178a9afdd6f4b4dfc9ee00281c76eb"
-- CPAN releases are not signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests.

metadata({
	name = "test-needs",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Skip tests when modules not available",
	website = "https://metacpan.org/dist/Test-Needs",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Graham Knop",
		website = "https://metacpan.org/author/HAARG",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Test-Needs", pacman = "perl-test-needs", apt = "libtest-needs-perl" },
	},
	tags = { "perl", "library", "testing" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/H/HA/HAARG/Test-Needs-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/H/HA/HAARG/Test-Needs-" .. version .. ".tar.gz",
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
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
		},
	},
})

local src = "Test-Needs-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then the staged module loads.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Test::Needs" })
	return true
end
