local version = ZOI.VERSION or "1.07"
-- CPAN releases are not signed. The hash matches Gentoo's Manifest; the
-- file's sha256 matches Arch Linux's PKGBUILD.
local sha512 = "d3716a597d586ee2ff29472ca7b13aaf67770299de31e5f12abafebc879bbe4a1e1dbc0025cf4f3dc29992955f26cffc3be387d974c3911af095d5b49e67a1c6"

metadata({
	name = "locale-gettext",
	repo = "core/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Permits access from Perl to the gettext() family of functions",
	website = "https://metacpan.org/dist/Locale-gettext",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kim Vandry",
		website = "https://metacpan.org/dist/Locale-gettext",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "i18n", "gettext" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/make",
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gettext",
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
		fetch() {
			for base in \
				"https://cpan.metacpan.org/authors/id/P/PV/PVANDRY"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "${2:-$1}" && return 0
			done
			return 1
		}
		fetch "Locale-gettext-$VER.tar.gz" "Locale-gettext-$VER.tar.gz"
		echo "$SHA512  Locale-gettext-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	cmd([[tar -xf "Locale-gettext-$VER.tar.gz"]], opts)
end

function build()
	cmd(
		[[
		cd "Locale-gettext-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "Locale-gettext-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" -name perllocal.pod -delete
		find "$ROOT" -name .packlist -delete
	]],
		opts
	)
	zlicense("Locale-gettext-" .. version .. "/README")
end

function test()
	cmd(
		[[
		find "$ROOT/usr/lib/perl5" -name gettext.pm | grep -q .
	]],
		opts
	)
	return true
end
