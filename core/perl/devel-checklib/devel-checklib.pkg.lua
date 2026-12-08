local version = ZOI.VERSION or "1.16"
local sha512 = "919da046cdd1f48e0ccd8a7734a98f3144c0005c8303b02b43aeedcd2cfc148c78f502f26a80ea2612279e2becf4948b408d8cbd4b7cc514519c5954ae4139cb"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "devel-checklib",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Check that a library is available",
	website = "https://metacpan.org/dist/Devel-CheckLib",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "MATTN",
		website = "https://metacpan.org/author/MATTN",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "build-tool" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/capture-tiny",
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
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://cpan.metacpan.org/authors/id/M/MA/MATTN/Devel-CheckLib-$VER.tar.gz" \
			-o "Devel-CheckLib-$VER.tar.gz"
		echo "$SHA512  Devel-CheckLib-$VER.tar.gz" | sha512sum -c -
		tar -xf "Devel-CheckLib-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Devel-CheckLib-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Devel-CheckLib-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	-- The distribution has no license file; this states its license.
	zlicense("Devel-CheckLib-" .. version .. "/lib/Devel/CheckLib.pm")
end

function test()
	cmd(
		[[
		find "$ROOT/usr" -name "*.pm" | grep -q .
	]],
		opts
	)
	return true
end
