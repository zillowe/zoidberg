local version = ZOI.VERSION or "2.38"
local sha512 = "b7eddf2fbefa4817e2b33be29b91529e2191cee413f0649a65afac10cd5d1cbdc9e04095c95eb9906903feb8d2185ec09a36155a41731f9b6c1cf37e9f8a729a"
-- CPAN releases are not signed. The hash matches Arch Linux's sha512sums
-- for the same CPAN tarball.

metadata({
	name = "timedate",
	repo = "core/perl",
	version = version,
	revision = "2",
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
