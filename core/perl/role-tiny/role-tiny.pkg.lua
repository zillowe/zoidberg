local version = ZOI.VERSION or "2.002005"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"34b41039113dff858b738541c949166d6f68310ae62cc009252b803b4bbaa8f56198dc852d3858e1ade940de3174866e00351e1094fe5b526e75b3fcf051430f"
-- CPAN releases are not signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests.

metadata({
	name = "role-tiny",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Roles: a nouvelle cuisine portion size slice of Moose",
	website = "https://metacpan.org/dist/Role-Tiny",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Matt S Trout and Graham Knop",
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
		hints = { dnf = "perl-Role-Tiny", pacman = "perl-role-tiny", apt = "librole-tiny-perl" },
	},
	tags = { "perl", "library", "oop" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/H/HA/HAARG/Role-Tiny-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/H/HA/HAARG/Role-Tiny-" .. version .. ".tar.gz",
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

local src = "Role-Tiny-" .. version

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
	perl.test_load({ "Role::Tiny" })
	return true
end
