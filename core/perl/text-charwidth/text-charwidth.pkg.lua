local version = ZOI.VERSION or "0.04"
local sha512 = "8ec7898fcd4a3bb6e9e36fbd50c28e023298f830fce33dafd1445de97732b337d3a6f9a075059a56592d0f118ba83c45e61fa4fd4a6d3bfbb2cd25215a061e1c"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "text-charwidth",
	repo = "core/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Get number of occupied columns of a string on terminal",
	website = "https://metacpan.org/dist/Text-CharWidth",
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
	tags = { "perl", "library", "terminal", "unicode" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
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
			"https://cpan.metacpan.org/authors/id/K/KU/KUBOTA/Text-CharWidth-$VER.tar.gz" \
			-o "Text-CharWidth-$VER.tar.gz"
		echo "$SHA512  Text-CharWidth-$VER.tar.gz" | sha512sum -c -
		tar -xf "Text-CharWidth-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Text-CharWidth-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Text-CharWidth-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	-- The distribution has no license file; this states its license.
	zlicense("Text-CharWidth-" .. version .. "/README")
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
