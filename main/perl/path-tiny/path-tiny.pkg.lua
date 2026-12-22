local version = ZOI.VERSION or "0.150"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
-- CPAN releases are not signed. The hash matches Fedora's sources file and Alpine
-- Linux's APKBUILD (SHA512).
local sha512 =
	"638ff4bf9b2a13c68793be8201a5452392ce38408a9d561a2d58067b40e5d24d27912964972f3e49cb4a3bc829ff7a4a86b47bda6b884c6edae6a4381839dec2"

-- Path::Tiny, a small file path utility module, as Arch Linux builds it
-- (Makefile.PL into the vendor directories). @main/freecell-solver's and
-- @main/black-hole-solver's code generators use it. Upstream's tests need
-- Test::MockRandom and Test::FailWarnings, which are not packaged; test()
-- uses the staged module instead.

metadata({
	name = "path-tiny",
	repo = "main/perl",
	version = version,
	revision = "1",
	description = "File path utility",
	website = "https://metacpan.org/dist/Path-Tiny",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Golden",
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
		hints = { dnf = "perl-Path-Tiny", pacman = "perl-path-tiny", apt = "libpath-tiny-perl" },
	},
	tags = { "perl", "library", "files" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/D/DA/DAGOLDEN/Path-Tiny-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/D/DA/DAGOLDEN/Path-Tiny-" .. version .. ".tar.gz",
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

local src = "Path-Tiny-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	perl.test_load({ "Path::Tiny" })
	sh.run([[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		perl -I"$ROOT$vendorlib" -MPath::Tiny -e 'my $f = Path::Tiny->tempfile; $f->spew("zoi"); exit($f->slurp eq "zoi" ? 0 : 1)'
	]])
	return true
end
