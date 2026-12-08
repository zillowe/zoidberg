local version = ZOI.VERSION or "2019.001"
local sha512 = "2d285f928db2ed32aefa741629ce9f9bee82e69c247eaa2c9145fdb4e9bae4441bf822e108cbffc3955369539474c3299f0a8f69026a5f9686aa8458a1d87f27"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "unicode-linebreak",
	repo = "core/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "UAX #14 Unicode Line Breaking Algorithm",
	website = "https://metacpan.org/dist/Unicode-LineBreak",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NEZUMI",
		website = "https://metacpan.org/author/NEZUMI",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "unicode", "text" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libthai",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/mime-charset",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/mime-charset",
			"zoi:@core/libthai",
			"zoi:@core/glibc",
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
			"https://cpan.metacpan.org/authors/id/N/NE/NEZUMI/Unicode-LineBreak-$VER.tar.gz" \
			-o "Unicode-LineBreak-$VER.tar.gz"
		echo "$SHA512  Unicode-LineBreak-$VER.tar.gz" | sha512sum -c -
		tar -xf "Unicode-LineBreak-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Unicode-LineBreak-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Unicode-LineBreak-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	-- The distribution has no license file; this states its license.
	zlicense("Unicode-LineBreak-" .. version .. "/README")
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
