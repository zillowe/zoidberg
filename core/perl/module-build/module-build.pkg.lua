local version = ZOI.VERSION or "0.4234"
local sha512 = "e2bbdd64f98b424ea7fd20e2ba301d34b77c9f2ecec28e3191fda63a056a12c0fb1cab1496419e9e9b8054db1a8d3fe92e1f033cdcdf021e1a086c8859905eca"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "module-build",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Build and install Perl modules",
	website = "https://metacpan.org/dist/Module-Build",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "LEONT",
		website = "https://metacpan.org/author/LEONT",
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
					"zoi:@core/perl/inc-latest",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/inc-latest",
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
			"https://cpan.metacpan.org/authors/id/L/LE/LEONT/Module-Build-$VER.tar.gz" \
			-o "Module-Build-$VER.tar.gz"
		echo "$SHA512  Module-Build-$VER.tar.gz" | sha512sum -c -
		tar -xf "Module-Build-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "Module-Build-$VER"
		perl Build.PL --installdirs=vendor
		./Build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Module-Build-$VER"
		./Build install --destdir="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("Module-Build-" .. version .. "/LICENSE")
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
