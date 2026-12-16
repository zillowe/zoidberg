local version = ZOI.VERSION or "1.78"
local sha512 = "3afef6528e66fbdea6e4f8d68ff647a5f431864272a1cea6f8863baec1def4b6e8e613b0a7e8e19088766af6eeee4360c905008b9db4f942e5be09db382e91b6"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Arch Linux's sha512sums.

metadata({
	name = "yaml-tiny",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Read/Write YAML files with as little code as possible",
	website = "https://metacpan.org/dist/YAML-Tiny",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "ETHER",
		website = "https://metacpan.org/author/ETHER",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "yaml" },
	sources = {
		{
			url = "https://cpan.metacpan.org/authors/id/E/ET/ETHER/YAML-Tiny-" .. version .. ".tar.gz",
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
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "YAML-Tiny-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "YAML-Tiny-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("YAML-Tiny-" .. version .. "/LICENSE")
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
