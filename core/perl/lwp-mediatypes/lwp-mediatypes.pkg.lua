local version = ZOI.VERSION or "6.05"
local sha512 = "cd47c478cefb10d18780d1ee59495d197056161ea73eeaa20b30122f4b99fcfb75c6cc56e3446abda848c2b8e47f7b21ff24036d5b17ebf29fd09dd716a9cfdb"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release.

metadata({
	name = "lwp-mediatypes",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Guess media type for a file or a URL",
	website = "https://metacpan.org/dist/LWP-MediaTypes",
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
	tags = { "perl", "library", "mime" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/perl",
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
			"https://cpan.metacpan.org/authors/id/O/OA/OALDERS/LWP-MediaTypes-$VER.tar.gz" \
			-o "LWP-MediaTypes-$VER.tar.gz"
		echo "$SHA512  LWP-MediaTypes-$VER.tar.gz" | sha512sum -c -
		tar -xf "LWP-MediaTypes-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "LWP-MediaTypes-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "LWP-MediaTypes-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("LWP-MediaTypes-" .. version .. "/LICENSE")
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
