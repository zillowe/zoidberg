local version = ZOI.VERSION or "2.15"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"427d21418516ff296b5a536a2d1f13b81b92d36f1c17c2366bc65fd2f05bf6afc7d02a4257033f53ee14d806b43e8d4322c6eac256d1c0e892926c4e7f878995"
-- CPAN releases are not signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests (Alpine Linux's checkdepends: Test::Fatal and
-- Test::Needs).

metadata({
	name = "class-method-modifiers",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Provides Moose-like method modifiers",
	website = "https://metacpan.org/dist/Class-Method-Modifiers",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shawn M Moore",
		website = "https://metacpan.org/author/ETHER",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Class-Method-Modifiers", pacman = "perl-class-method-modifiers", apt = "libclass-method-modifiers-perl" },
	},
	tags = { "perl", "library", "oop" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/E/ET/ETHER/Class-Method-Modifiers-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/E/ET/ETHER/Class-Method-Modifiers-" .. version .. ".tar.gz",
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
	test = {
		required = {
			"zoi:@core/perl/test-fatal",
			"zoi:@core/perl/test-needs",
		},
	},
})

local src = "Class-Method-Modifiers-" .. version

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
	perl.test_load({ "Class::Method::Modifiers" })
	return true
end
