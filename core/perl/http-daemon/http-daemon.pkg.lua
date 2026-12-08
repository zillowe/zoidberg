local version = ZOI.VERSION or "6.17"
local sha512 = "a745babab5165e5948014adf6b5f3e628730cfd472327835169174836002fb252e053165a4f99621d855b2b7adb9b15d52c2952114e16e79752cdeb2faf421d9"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release.

metadata({
	name = "http-daemon",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "A simple http server class",
	website = "https://metacpan.org/dist/HTTP-Daemon",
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
	tags = { "perl", "library", "http", "server" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/perl/http-date",
					"zoi:@core/perl/http-message",
					"zoi:@core/perl/lwp-mediatypes",
					"zoi:@core/perl/module-build-tiny",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
			"zoi:@core/perl/http-date",
			"zoi:@core/perl/http-message",
			"zoi:@core/perl/lwp-mediatypes",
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
			"https://cpan.metacpan.org/authors/id/O/OA/OALDERS/HTTP-Daemon-$VER.tar.gz" \
			-o "HTTP-Daemon-$VER.tar.gz"
		echo "$SHA512  HTTP-Daemon-$VER.tar.gz" | sha512sum -c -
		tar -xf "HTTP-Daemon-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "HTTP-Daemon-$VER"
		perl Build.PL --installdirs=vendor
		./Build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "HTTP-Daemon-$VER"
		./Build install --destdir="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	zlicense("HTTP-Daemon-" .. version .. "/LICENCE")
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
