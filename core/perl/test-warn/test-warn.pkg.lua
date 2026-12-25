local version = ZOI.VERSION or "0.37"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"908f3c5c68463ab72f70759032116465f4f63519dd5112666dd6ddcfd5e52163fd433d9eb459dafd721d85c64464549476c6e0bfcfff56d27cf44689fadfce67"
-- CPAN releases are not signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests.

metadata({
	name = "test-warn",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Perl extension to test methods for warnings",
	website = "https://metacpan.org/dist/Test-Warn",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Janek Schleicher and Alexandr Ciornii",
		website = "https://metacpan.org/author/BIGJ",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Test-Warn", pacman = "perl-test-warn", apt = "libtest-warn-perl" },
	},
	tags = { "perl", "library", "testing" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/B/BI/BIGJ/Test-Warn-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/B/BI/BIGJ/Test-Warn-" .. version .. ".tar.gz",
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
			"zoi:@core/perl/sub-uplevel",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/perl/sub-uplevel",
		},
	},
})

local src = "Test-Warn-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	-- The distribution has no license file; its README states the license.
	zlicense(src .. "/README")
end

function test()
	-- Upstream's tests; then the staged module loads.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Test::Warn" })
	return true
end
