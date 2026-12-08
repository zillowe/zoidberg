local version = ZOI.VERSION or "3.24"
local sha512 = "e13e4f0dcc49cf8c4ab7cacfa82fb0c8be3a24f7013ab55003b1c0079cbd5b8bb6912ce1b8af794f89791a097c31558b113c9845807e428ccf5d97c3c38b9e24"
-- CPAN releases are not signed. The hash was checked against the sha256
-- CPAN publishes for the release and Gentoo's Manifest.

metadata({
	name = "html-tagset",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Data tables useful in parsing HTML",
	website = "https://metacpan.org/dist/HTML-Tagset",
	license = "Artistic-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "PETDANCE",
		website = "https://metacpan.org/author/PETDANCE",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "perl", "library", "html" },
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
			"https://cpan.metacpan.org/authors/id/P/PE/PETDANCE/HTML-Tagset-$VER.tar.gz" \
			-o "HTML-Tagset-$VER.tar.gz"
		echo "$SHA512  HTML-Tagset-$VER.tar.gz" | sha512sum -c -
		tar -xf "HTML-Tagset-$VER.tar.gz"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "HTML-Tagset-$VER"
		PERL_MM_USE_DEFAULT=1 perl Makefile.PL INSTALLDIRS=vendor
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "HTML-Tagset-$VER"
		make install DESTDIR="$ROOT"
		find "$ROOT" \( -name perllocal.pod -o -name .packlist \) -delete
	]],
		opts
	)
	-- The distribution has no license file; this states its license.
	zlicense("HTML-Tagset-" .. version .. "/README.md")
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
