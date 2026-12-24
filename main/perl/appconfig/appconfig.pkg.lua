local version = ZOI.VERSION or "1.71"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
-- CPAN releases are not signed. The hash matches Alpine Linux's APKBUILD (SHA512).
local sha512 =
	"cbd58601ce0ea6c237e86b8b013cf75e552914263f56b1ab26b8079bff75b28ca2bb35585bfaa187b611afa969767c25494d3ec2a6b3ff5d1aecd2f9ffa8df72"

-- AppConfig, the configuration file and command-line option reader that
-- @main/perl/template-toolkit uses, as Arch Linux builds it, with
-- upstream's tests.

metadata({
	name = "appconfig",
	repo = "main/perl",
	version = version,
	revision = "1",
	description = "Perl5 module for reading configuration files and parsing command line arguments",
	website = "https://metacpan.org/dist/AppConfig",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andy Wardley and Neil Bowers",
		website = "https://metacpan.org/author/NEILB",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-AppConfig", pacman = "perl-appconfig", apt = "libappconfig-perl" },
	},
	tags = { "perl", "library", "configuration" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/N/NE/NEILB/AppConfig-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/N/NE/NEILB/AppConfig-" .. version .. ".tar.gz",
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

local src = "AppConfig-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then the staged module.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "AppConfig", "AppConfig::State" })
	return true
end
