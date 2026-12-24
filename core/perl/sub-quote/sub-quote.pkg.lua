local version = ZOI.VERSION or "2.006009"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"39328f6cf0b690c7e37600554fc0492b7f7f9fad80816a02ea038763edb9039c893ae05fe25ce27b8e4410f91c363ba4110e08a0eede18ef387fca5f5c548c85"
-- CPAN releases are not signed. The hash matches Alpine Linux's
-- APKBUILD (sha512).

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests. Sub::Defer comes with it.

metadata({
	name = "sub-quote",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Efficient generation of subroutines via string eval",
	website = "https://metacpan.org/dist/Sub-Quote",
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
		hints = { dnf = "perl-Sub-Quote", pacman = "perl-sub-quote", apt = "libsub-quote-perl" },
	},
	tags = { "perl", "library" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/H/HA/HAARG/Sub-Quote-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/H/HA/HAARG/Sub-Quote-" .. version .. ".tar.gz",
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

local src = "Sub-Quote-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then a quoted sub from the staged module runs.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Sub::Quote", "Sub::Defer" })
	sh.run([[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		perl -I"$ROOT$vendorlib" -MSub::Quote=quote_sub -e 'my $s = quote_sub q{ $_[0] * 2 }; exit($s->(21) == 42 ? 0 : 1)'
	]])
	return true
end
