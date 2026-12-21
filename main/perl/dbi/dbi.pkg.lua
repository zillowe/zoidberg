local version = ZOI.VERSION or "1.656"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"c509df515706123f2bb5576708eca92d2ce9b3cf556671c762733f23ab2ec917146ba6ebf41638477c6e2bc53c1208ec64bdbe4467396a78aa252a5bde7ccf4c"
-- CPAN releases are not signed. The hash matches Alpine Linux's APKBUILD
-- (sha512); its sha256 is the one MetaCPAN publishes.

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests: DBI, Perl's database interface (DBD::MariaDB, and so
-- MariaDB's mytop, drive databases through it), and its programs
-- dbilogstrip, dbiprof and dbiproxy.

metadata({
	name = "dbi",
	repo = "main/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Database independent interface for Perl",
	website = "https://metacpan.org/dist/DBI",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tim Bunce and H.Merijn Brand",
		website = "https://metacpan.org/dist/DBI",
	},
	bins = { "dbilogstrip", "dbiprof", "dbiproxy" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-DBI", pacman = "perl-dbi", apt = "libdbi-perl" },
	},
	tags = { "perl", "library", "database" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/H/HM/HMBRAND/DBI-" .. version .. ".tgz",
				"https://www.cpan.org/authors/id/H/HM/HMBRAND/DBI-" .. version .. ".tgz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/perl",
		},
	},
})

local src = "DBI-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then the staged modules load and a statement fetches
	-- rows through DBD::Sponge.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "DBI", "DBD::File", "DBD::DBM" })
	sh.run([=[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
		perl -I"$ROOT$vendorlib" -I"$ROOT$vendorarch" -MDBI -e 'my $d = DBI->connect("dbi:Sponge:", "", "", { RaiseError => 1 }); my $s = $d->prepare("q", { rows => [[1, "a"], [2, "b"]], NAME => [qw(n s)] }); exit(@{ $s->fetchall_arrayref } == 2 ? 0 : 1)'
	]=])
	return true
end
