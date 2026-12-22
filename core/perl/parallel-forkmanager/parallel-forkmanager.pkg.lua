local version = ZOI.VERSION or "2.04"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"3c83ba605705022ea9b371ac4add75c4076399682585aba9ae1458acc327215de673d29f8e1241b445d4cf9c3cd3b0365dbaac83eff7aae8d07263a50db0ab76"
-- CPAN releases are not signed. The hash matches Alpine Linux's
-- APKBUILD (sha512) and Arch Linux's sha256sums.

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests (Arch's checkdepends: Test::Warn). cloc's --processes
-- uses it.

metadata({
	name = "parallel-forkmanager",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "A simple parallel processing fork manager",
	website = "https://metacpan.org/dist/Parallel-ForkManager",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Balázs Szabó, Szabó Balázs and Yanick Champoux",
		website = "https://metacpan.org/author/YANICK",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Parallel-ForkManager", pacman = "perl-parallel-forkmanager", apt = "libparallel-forkmanager-perl" },
	},
	tags = { "perl", "library", "process" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/Y/YA/YANICK/Parallel-ForkManager-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/Y/YA/YANICK/Parallel-ForkManager-" .. version .. ".tar.gz",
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
			"zoi:@core/perl/moo",
		},
	},
	test = {
		required = {
			"zoi:@core/perl/moo",
			"zoi:@core/perl/test-warn",
		},
	},
})

local src = "Parallel-ForkManager-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	-- The distribution has no license file; its README states the license
	-- (Perl's own terms).
	zlicense(src .. "/README.mkdn")
end

function test()
	-- Upstream's tests; then four children of the staged
	-- module's fork manager hand their exit codes to the parent.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Parallel::ForkManager" })
	sh.run([[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		perl -I"$ROOT$vendorlib" -MParallel::ForkManager -e 'my $pm = Parallel::ForkManager->new(2); my $n = 0; $pm->run_on_finish(sub { $n += $_[1] }); for my $i (1 .. 4) { $pm->start and next; $pm->finish($i) } $pm->wait_all_children; exit($n == 10 ? 0 : 1)'
	]])
	return true
end
