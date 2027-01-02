local version = ZOI.VERSION or "2.40"
local sha512 = "ca047e5fa5416a029b5fbdf466f9a70178f017db3862b4e1ecde4081403e592060e532004da420f8b5d9e9305222fa55a5b3a35789ec77ba49d021ec2302d170"
-- CPAN releases are not signed. The hash matches Alpine Linux's
-- APKBUILD and Fedora's sources file (sha512).

metadata({
	name = "timedate",
	repo = "core/perl",
	version = version,
	revision = "1",
	-- Moved from @core/perl-timedate.
	replaces = { "@core/perl-timedate<=2.35" },
	description = "Date formating subroutines",
	website = "https://metacpan.org/release/TimeDate",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Graham Barr",
		website = "https://metacpan.org/release/TimeDate",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "date" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/A/AT/ATOOMIC/TimeDate-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/A/AT/ATOOMIC/TimeDate-" .. version .. ".tar.gz",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		CPAN_PATH = "A/AT/ATOOMIC",
		PERL_MM_USE_DEFAULT = "1",
		PERL_AUTOINSTALL = "--skipdeps",
	},
}

function build()
	cmd(
		[[
		cd "TimeDate-$VER"
		perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "TimeDate-$VER"
		make DESTDIR="$ROOT" install
		# Build-host bookkeeping files that must not be shipped
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
		find "$ROOT" -depth -type d -empty -delete
	]],
		opts
	)
	zlicense("TimeDate-" .. version .. "/LICENSE")
	zdoc("TimeDate-" .. version .. "/README")
end

function test()
	cmd(
		[[
		perl -I"$ROOT/usr/share/perl5/vendor_perl" -MDate::Parse \
			-e 'str2time("Thu, 01 Jan 1970 00:01:00 GMT") == 60 or exit 1'
	]],
		opts
	)
	return true
end
