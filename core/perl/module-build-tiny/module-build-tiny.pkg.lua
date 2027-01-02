local version = ZOI.VERSION or "0.054"
local sha512 = "8c2c12001b4c9a2be2dc7c95532c267805dc3ae3c6ebd7a12e745f6ad7416e2797d7659a9439941723538d9c585a1d00a0ea4fd05e164d05dcb83a882d92d022"
-- CPAN releases are not signed. The hash matches Arch Linux's PKGBUILD and
-- Fedora's sources file (sha512).

metadata({
	name = "module-build-tiny",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "A tiny replacement for Module::Build",
	website = "https://metacpan.org/dist/Module-Build-Tiny",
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
	sources = {
		{
			url = "https://cpan.metacpan.org/authors/id/L/LE/LEONT/Module-Build-Tiny-" .. version .. ".tar.gz",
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
					"zoi:@core/perl/cpan-requirements-dynamic",
					"zoi:@core/perl/extutils-config",
					"zoi:@core/perl/extutils-helpers",
					"zoi:@core/perl/extutils-installpaths",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/extutils-config",
			"zoi:@core/perl/extutils-helpers",
			"zoi:@core/perl/extutils-installpaths",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	cmd(
		[[
		cd "Module-Build-Tiny-$VER"
		perl Build.PL --installdirs=vendor
		./Build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Module-Build-Tiny-$VER"
		./Build install --destdir="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("Module-Build-Tiny-" .. version .. "/LICENSE")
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
