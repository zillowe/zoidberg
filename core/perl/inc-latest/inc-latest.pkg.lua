local version = ZOI.VERSION or "0.500"
local sha512 = "b312d1dfce963322796bc0127f0ecd82c12baacf9e5df40d9acc093221edd80f3696ce6d9f185ed24b21983147363d1d0ff3e273b8b5ce7559a6f16983a1385c"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release.

metadata({
	name = "inc-latest",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Use modules bundled in inc/ if they are newer than installed ones",
	website = "https://metacpan.org/dist/inc-latest",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "DAGOLDEN",
		website = "https://metacpan.org/author/DAGOLDEN",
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
			"https://cpan.metacpan.org/authors/id/D/DA/DAGOLDEN/inc-latest-$VER.tar.gz" \
			-o "inc-latest-$VER.tar.gz"
		echo "$SHA512  inc-latest-$VER.tar.gz" | sha512sum -c -
		tar -xf "inc-latest-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "inc-latest-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "inc-latest-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("inc-latest-" .. version .. "/LICENSE")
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
