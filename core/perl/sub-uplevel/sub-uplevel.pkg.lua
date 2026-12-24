local version = ZOI.VERSION or "0.2800"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"655bab9441bc81e4002db2e715b5c1f771ee35a03bc643a44d4a279aca55431fe17e64332919311a51db2dc02c16b5f97c5751595e61ad0ab96cd0a10ac2d230"
-- CPAN releases are not signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests.

metadata({
	name = "sub-uplevel",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Apparently run a function in a higher stack frame",
	website = "https://metacpan.org/dist/Sub-Uplevel",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Golden and Michael G Schwern",
		website = "https://metacpan.org/author/DAGOLDEN",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Sub-Uplevel", pacman = "perl-sub-uplevel", apt = "libsub-uplevel-perl" },
	},
	tags = { "perl", "library", "testing" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/D/DA/DAGOLDEN/Sub-Uplevel-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/D/DA/DAGOLDEN/Sub-Uplevel-" .. version .. ".tar.gz",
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

local src = "Sub-Uplevel-" .. version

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
	perl.test_load({ "Sub::Uplevel" })
	return true
end
