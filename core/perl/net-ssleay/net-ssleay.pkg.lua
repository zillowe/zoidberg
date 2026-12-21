local version = ZOI.VERSION or "2.00"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
local sha256 =
	"627696f75665d85f6ad0a1b46bbe1e2aec0d4e6a194d9b7168c81f477df8923f"
-- CPAN releases are not signed. The sha256 is the one MetaCPAN publishes
-- for the release (Arch and Alpine Linux are at 1.96).

-- As Arch Linux builds it (Makefile.PL into the vendor directories,
-- answering its prompt with the default: no tests over the network), with
-- upstream's tests: Perl bindings to OpenSSL (IO::Socket::SSL is built on
-- them). 2.00 supports OpenSSL 4 itself (Arch Linux patches 1.96 for it)
-- and fixes CVE-2026-92292 in Net::SSLeay::Handle.

metadata({
	name = "net-ssleay",
	repo = "core/perl",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Perl bindings for OpenSSL and LibreSSL",
	website = "https://metacpan.org/dist/Net-SSLeay",
	license = "Artistic-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Sampo Kellomaki, Florian Ragwitz, Mike McCauley, Chris Novakovic and Tuure Vartiainen",
		website = "https://github.com/radiator-software/p5-net-ssleay",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "perl-Net-SSLeay", pacman = "perl-net-ssleay", apt = "libnet-ssleay-perl" },
	},
	tags = { "perl", "library", "tls", "crypto" },
	sources = {
		{
			url = {
				"https://cpan.metacpan.org/authors/id/C/CH/CHRISN/Net-SSLeay-" .. version .. ".tar.gz",
				"https://www.cpan.org/authors/id/C/CH/CHRISN/Net-SSLeay-" .. version .. ".tar.gz",
			},
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/perl",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/openssl",
			"zoi:@core/perl",
		},
	},
})

local src = "Net-SSLeay-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests; then the staged modules load and it initializes
	-- OpenSSL 4.
	sh.run([[cd "$SRC" && make test]], { SRC = src })
	perl.test_load({ "Net::SSLeay", "Net::SSLeay::Handle" })
	sh.run([=[
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		vendorarch="$(perl -MConfig -e 'print $Config{vendorarch}')"
		perl -I"$ROOT$vendorlib" -I"$ROOT$vendorarch" -MNet::SSLeay -e 'Net::SSLeay::initialize(); exit(Net::SSLeay::SSLeay() >= 0x40000000 ? 0 : 1)'
	]=])
	return true
end
