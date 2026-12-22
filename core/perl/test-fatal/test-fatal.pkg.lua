local version = ZOI.VERSION or "0.019"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha256 =
	"d8f6b6c87bb399a7d60c295a94a4b741a85b23889cfd6b72f1ff62f0c55cf70b"
-- CPAN releases are not signed. The sha256 is the one MetaCPAN
-- publishes for the release (Alpine Linux is at 0.018).

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests.

metadata({
	name = "test-fatal",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Incredibly simple helpers for testing code with exceptions",
	website = "https://metacpan.org/dist/Test-Fatal",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Ricardo Signes",
		website = "https://metacpan.org/author/RJBS",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Test-Fatal", pacman = "perl-test-fatal", apt = "libtest-fatal-perl" },
	},
	tags = { "perl", "library", "testing" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/R/RJ/RJBS/Test-Fatal-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/R/RJ/RJBS/Test-Fatal-" .. version .. ".tar.gz",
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
			"zoi:@core/perl/try-tiny",
		},
	},
	-- What the package imports: Zoi installs the test group for test(), not
	-- the runtime one.
	test = {
		required = {
			"zoi:@core/perl/try-tiny",
		},
	},
})

local src = "Test-Fatal-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then the staged module catches an exception.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Test::Fatal" })
	sh.run([[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		perl -I"$ROOT$vendorlib" -MTest::Fatal -e 'exit(exception { die "boom\n" } eq "boom\n" ? 0 : 1)'
	]])
	return true
end
