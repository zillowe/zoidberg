local version = ZOI.VERSION or "0.06"
local sha512 = "14ff46154f198ae743f1bf354d6bb020968b1e3c3996e882c871e0a0067ad1d6b50911e69aec31380200d64bc4ab46ca1829cce1206ad43406fab89fa7e6c0af"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "text-wrapi18n",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Line wrapping module with support for multibyte, fullwidth, and combining characters and languages without whitespaces between words",
	website = "https://metacpan.org/dist/Text-WrapI18N",
	license = "GPL-1.0-or-later OR Artistic-1.0-Perl",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "KUBOTA",
		website = "https://metacpan.org/author/KUBOTA",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "text", "unicode" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/text-charwidth",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/text-charwidth",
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
			"https://cpan.metacpan.org/authors/id/K/KU/KUBOTA/Text-WrapI18N-$VER.tar.gz" \
			-o "Text-WrapI18N-$VER.tar.gz"
		echo "$SHA512  Text-WrapI18N-$VER.tar.gz" | sha512sum -c -
		tar -xf "Text-WrapI18N-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Text-WrapI18N-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Text-WrapI18N-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	-- The distribution has no license file; this states its license.
	zlicense("Text-WrapI18N-" .. version .. "/README")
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
