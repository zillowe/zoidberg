local version = ZOI.VERSION or "3.87"
local sha512 = "c204bfb762466f755670713ab3768a9942fe63a7d60f4827a1358b0b5a1c56940fe9b893795d34266e27dafda0ff344fd30937a03d5f7f2f8d946287c332d278"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release.

metadata({
	name = "html-parser",
	repo = "core/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "HTML parser class",
	website = "https://metacpan.org/dist/HTML-Parser",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "OALDERS",
		website = "https://metacpan.org/author/OALDERS",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "html", "parser" },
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
					"zoi:@core/perl/html-tagset",
					"zoi:@core/perl/http-message",
					"zoi:@core/perl/uri",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/html-tagset",
			"zoi:@core/perl/http-message",
			"zoi:@core/perl/uri",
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
			"https://cpan.metacpan.org/authors/id/O/OA/OALDERS/HTML-Parser-$VER.tar.gz" \
			-o "HTML-Parser-$VER.tar.gz"
		echo "$SHA512  HTML-Parser-$VER.tar.gz" | sha512sum -c -
		tar -xf "HTML-Parser-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "HTML-Parser-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "HTML-Parser-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("HTML-Parser-" .. version .. "/LICENSE")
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
