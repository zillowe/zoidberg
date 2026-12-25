local version = ZOI.VERSION or "1.24"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha256 =
	"f977a25b4116a0a95a7c8a894fd37097abe19af9a6a9ed4d800604ec17873fe4"
-- CPAN releases are not signed. The sha256 is the one MetaCPAN publishes
-- for the release.

-- As Arch Linux builds it (Makefile.PL into the vendor directories, against
-- MariaDB Connector/C found with mariadb_config): DBD::MariaDB, the DBI
-- driver for MariaDB and MySQL (MariaDB's mytop uses it).
--
-- Arch Linux's check() starts a MariaDB server for upstream's tests;
-- MariaDB's mytop depends on this package, so test() runs the tests that
-- need no server (the rest skip themselves) and loads the driver.

metadata({
	name = "dbd-mariadb",
	repo = "main/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "MariaDB and MySQL driver for the Perl5 Database Interface (DBI)",
	website = "https://metacpan.org/dist/DBD-MariaDB",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Pali Rohar",
		website = "https://metacpan.org/author/PALI",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-DBD-MariaDB", pacman = "perl-dbd-mariadb", apt = "libdbd-mariadb-perl" },
	},
	tags = { "perl", "library", "database", "mariadb" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/P/PA/PALI/DBD-MariaDB-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/P/PA/PALI/DBD-MariaDB-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/mariadb-connector-c",
					"zoi:@core/perl",
					"zoi:@core/perl/devel-checklib",
					"zoi:@core/tar",
					"zoi:@main/perl/dbi",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/mariadb-connector-c",
			"zoi:@core/perl",
			"zoi:@main/perl/dbi",
		},
	},
})

local src = "DBD-MariaDB-" .. version

function build()
	sh.run(
		[[
		cd "$SRC"
		# These need Test::Deep (not packaged) before they look for a server
		# and skip themselves.
		rm t/11data_sources.t t/40types.t t/78use_result.t t/87async.t
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor --testsocket=/nonexistent/mysql.sock
		make
	]],
		{ SRC = src }
	)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then the staged modules load and DBI lists the staged
	-- driver.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "DBD::MariaDB" })
	sh.run([=[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
		perl -I"$ROOT$vendorlib" -I"$ROOT$vendorarch" -MDBI -e 'exit((grep { $_ eq "MariaDB" } DBI->available_drivers) ? 0 : 1)'
	]=])
	return true
end
