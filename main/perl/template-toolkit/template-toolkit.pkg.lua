local version = ZOI.VERSION or "3.107"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
-- CPAN releases are not signed. The hash matches Fedora's sources file (SHA512).
-- CPAN no longer has this release (404), so Fedora's copy is the fallback.
local sha512 =
	"bdf1c3e9393b01ce1a3c9c3816277f4d5000b2f41d1691bc36b17a9203ab0aea13c485f7347a0131509d8a8308d964ed3c66feaf7b1881e7e639ca892f259d95"

-- The Template Toolkit, Perl's template processing system (with its XS
-- stash), as Arch Linux builds it. @main/freecell-solver's code generator
-- uses it. Upstream's tests (some need Image::Info, Pod::POM and
-- Test::LeakTrace, which are not packaged, and are skipped without them)
-- run in test(). Upstream ships no separate license file: README.md has
-- the copyright and license notice.

metadata({
	name = "template-toolkit",
	repo = "main/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Template processing system",
	website = "https://metacpan.org/dist/Template-Toolkit",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andy Wardley and the Template Toolkit contributors",
		website = "https://metacpan.org/author/TODDR",
	},
	bins = { "tpage", "ttree" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Template-Toolkit", pacman = "perl-template-toolkit", apt = "libtemplate-perl" },
	},
	tags = { "perl", "library", "templates" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/T/TO/TODDR/Template-Toolkit-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/T/TO/TODDR/Template-Toolkit-" .. version .. ".tar.gz",
				"https://src.fedoraproject.org/repo/pkgs/perl-Template-Toolkit/Template-Toolkit-" .. version .. ".tar.gz/sha512/" .. sha512 .. "/Template-Toolkit-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/tar",
					"zoi:@main/perl/appconfig",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/perl",
			"zoi:@main/perl/appconfig",
		},
	},
})

local src = "Template-Toolkit-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/README.md")
end

function test()
	-- Upstream's tests; then a template rendered with the staged module and
	-- its XS stash.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Template", "Template::Stash::XS" })
	sh.run([[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
		out="$(perl -I"$ROOT$vendorlib" -I"$ROOT$vendorarch" -MTemplate -e 'my $t = Template->new(STASH => do { require Template::Stash::XS; Template::Stash::XS->new }); my $o; $t->process(\"[% x %]-[% y.join(\",\") %]", { x => "zoi", y => [1, 2] }, \$o) or die $t->error; print $o')"
		test "$out" = "zoi-1,2"
	]])
	return true
end
