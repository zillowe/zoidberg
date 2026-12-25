local version = ZOI.VERSION or "2.005005"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha256 =
	"fb5a2952649faed07373f220b78004a9c6aba387739133740c1770e9b1f4b108"
-- CPAN releases are not signed. The sha256 matches Arch Linux's
-- sha256sums and the one MetaCPAN publishes.

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests (Arch's makedepends: Test::Fatal). Arch Linux also
-- lists Devel::GlobalDestruction, Import::Into and Module::Runtime, which
-- Moo 2.005 no longer uses (its META lists only Class::Method::Modifiers,
-- Role::Tiny and Sub::Quote); they are left out.

metadata({
	name = "moo",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Minimalist Object Orientation (with Moose compatibility)",
	website = "https://metacpan.org/dist/Moo",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Matt S Trout and the Moo contributors",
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
		hints = { dnf = "perl-Moo", pacman = "perl-moo", apt = "libmoo-perl" },
	},
	tags = { "perl", "library", "oop" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/H/HA/HAARG/Moo-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/H/HA/HAARG/Moo-" .. version .. ".tar.gz",
			},
			sha256 = sha256,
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
			"zoi:@core/perl/class-method-modifiers",
			"zoi:@core/perl/role-tiny",
			"zoi:@core/perl/sub-quote",
		},
	},
	test = {
		required = {
			"zoi:@core/perl/class-method-modifiers",
			"zoi:@core/perl/role-tiny",
			"zoi:@core/perl/sub-quote",
			"zoi:@core/perl/test-fatal",
		},
	},
})

local src = "Moo-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then a class built with the staged module.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Moo", "Moo::Role" })
	sh.run([[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		perl -I"$ROOT$vendorlib" -e 'package P; use Moo; has x => (is => "ro", required => 1); package main; exit(P->new(x => 7)->x == 7 ? 0 : 1)'
	]])
	return true
end
