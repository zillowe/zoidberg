local version = ZOI.VERSION or "0.17032"
local sha512 = "343c5ab63aa56509c8d735e63bdf6f622cb9d4626239b9d9d1321f9d7664a21ec6a4e569416336a87304513e45e76a3b1ee0e8b760c5cf1f1739a963bdf9aadd"
-- CPAN releases are not signed. The hash matches Arch Linux's sha512sums
-- for the same CPAN tarball.

metadata({
	name = "error",
	repo = "core/perl",
	version = version,
	revision = "2",
	-- Moved from @core/perl-error.
	replaces = { "@core/perl-error<=0.17031" },
	description = "Perl/CPAN Error module - Error/exception handling in an OO-ish way",
	website = "https://metacpan.org/release/Error",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Shlomi Fish",
		website = "https://metacpan.org/release/Error",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "error-handling" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/S/SH/SHLOMIF/Error-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/S/SH/SHLOMIF/Error-" .. version .. ".tar.gz",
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
		CPAN_PATH = "S/SH/SHLOMIF",
		PERL_MM_USE_DEFAULT = "1",
		PERL_AUTOINSTALL = "--skipdeps",
	},
}

function build()
	cmd(
		[[
		cd "Error-$VER"
		perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Error-$VER"
		make DESTDIR="$ROOT" install
		# Build-host bookkeeping files that must not be shipped
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
		find "$ROOT" -depth -type d -empty -delete
	]],
		opts
	)
	zlicense("Error-" .. version .. "/LICENSE")
	zdoc("Error-" .. version .. "/README")
end

function test()
	cmd([[perl -I"$ROOT/usr/share/perl5/vendor_perl" -MError -e 1]], opts)
	return true
end
