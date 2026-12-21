local version = ZOI.VERSION or "1.52"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha512 =
	"9b078488e1da8b907f5f3a46452aa9bfd49db61f1539d076dccebf9a8b476eaf0f539f00badc9c500b1e732a8827331b2286375924986efb990367767eeb8365"
-- CPAN releases are not signed. The hash matches Alpine Linux's APKBUILD
-- (sha512); its sha256 is the one MetaCPAN publishes.

-- As Arch Linux builds it (Makefile.PL into the vendor directories), with
-- upstream's tests: Test::Pod checks POD documentation for errors (CPAN
-- distributions' POD tests use it).

metadata({
	name = "test-pod",
	repo = "core/perl",
	version = version,
	revision = "1",
	description = "Check for POD errors in files",
	website = "https://metacpan.org/dist/Test-Pod",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andy Lester, David E. Wheeler and Karen Etheridge",
		website = "https://metacpan.org/dist/Test-Pod",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Test-Pod", pacman = "perl-test-pod", apt = "libtest-pod-perl" },
	},
	tags = { "perl", "library", "testing", "documentation" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/E/ET/ETHER/Test-Pod-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/E/ET/ETHER/Test-Pod-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/perl",
					"zoi:@core/tar",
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

local src = "Test-Pod-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	-- The distribution has no license file; its README states the license.
	zlicense(src .. "/README")
end

function test()
	-- Upstream's tests; then the staged modules load and the staged module
	-- passes its own POD.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Test::Pod" })
	sh.run([=[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
		perl -I"$ROOT$vendorlib" -I"$ROOT$vendorarch" -MTest::Pod -e 'all_pod_files_ok("'"$ROOT$vendorlib"'/Test/Pod.pm")'
	]=])
	return true
end
