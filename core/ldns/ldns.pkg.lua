local version = ZOI.VERSION or "1.9.2"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"a5f9c969a8d0d9359a77ef03614e17876ae237357508ec9525908069f34cf3fd00b1c2a31ca1b67767cf5cd920d1313651d50109769b2a36ad0c21774f03380e"
-- The hash matches Gentoo's Manifest, Fedora's sources and Alpine's
-- APKBUILD (sha512) for the same release tarball.
-- Arch Linux builds the 1.9.2 git tag signed by Willem Toorop
-- (DC34EE5DB2417BCC151E5100E5F8F8212F77A498); the release tarball used here
-- is signed instead with the NLnet Labs releases signing key G2, from
-- keyserver.ubuntu.com, whose fingerprint matches the key Fedora verifies
-- the same tarball with.
local signing_key = "231018690C4D903EF419146AA144323DEAACDF45"

-- As Arch Linux builds it. Upstream's test suite (tpkg) is not in the
-- release tarball and Arch runs none; test() signs and verifies a zone with
-- the staged tools.

metadata({
	name = "ldns",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Fast DNS library supporting recent RFCs",
	website = "https://www.nlnetlabs.nl/projects/ldns/",
	git = "https://github.com/NLnetLabs/ldns",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NLnet Labs",
		website = "https://www.nlnetlabs.nl/",
	},
	bins = {
		"drill",
		"ldns-chaos",
		"ldns-compare-zones",
		"ldns-config",
		"ldns-dane",
		"ldns-dpa",
		"ldns-gen-zone",
		"ldns-key2ds",
		"ldns-keyfetcher",
		"ldns-keygen",
		"ldns-mx",
		"ldns-notify",
		"ldns-nsec3-hash",
		"ldns-read-zone",
		"ldns-resolver",
		"ldns-revoke",
		"ldns-rrsig",
		"ldns-signzone",
		"ldns-test-edns",
		"ldns-testns",
		"ldns-update",
		"ldns-verify-zone",
		"ldns-version",
		"ldns-walk",
		"ldns-zcat",
		"ldns-zsplit",
		"ldnsd",
	},
	provides = {
		"drill",
		"libldns.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libldns.so.3" },
		hints = { dnf = "ldns", pacman = "ldns" },
	},
	tags = { "c", "library", "dns" },
	sources = {
		{
			url = "https://nlnetlabs.nl/downloads/ldns/ldns-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- autoreconf and libtoolize, as Arch Linux runs them
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libpcap",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/openssl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dnssec-anchors",
			"zoi:@core/openssl",
		},
		optional = {
			"zoi:@core/libpcap: ldns-dpa tool",
		},
	},
})

local src = "ldns-" .. version

function prepare()
	-- As Arch Linux.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			autoreconf -fi
			libtoolize -c --install
		]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: drill and the example tools,
	-- with the root zone's trust anchors from dnssec-anchors.
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--disable-rpath",
		"--with-drill",
		"--with-examples",
		"--with-trust-anchor=/etc/trusted-key.key",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/LICENSE")
end

function test()
	-- A DNSSEC round trip with the staged tools, offline: a key made with
	-- ldns-keygen signs a zone (ldns-signzone), which ldns-verify-zone
	-- accepts, and rejects once a signed record is changed.
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		B="$ROOT/usr/bin"
		"$B/drill" -v | grep -q 'drill version'
		w="$(mktemp -d "$PWD/ldns-test.XXXXXX")"
		cd "$w"
		cat > zoi.test.zone <<'ZONE'
$ORIGIN zoi.test.
$TTL 3600
@	IN SOA ns1 admin 1 7200 3600 1209600 3600
@	IN NS ns1
ns1	IN A 192.0.2.1
www	IN A 192.0.2.2
ZONE
		"$B/ldns-read-zone" zoi.test.zone | grep -q '^www.zoi.test.'
		k="$("$B/ldns-keygen" -a ECDSAP256SHA256 zoi.test)"
		"$B/ldns-signzone" zoi.test.zone "$k"
		grep -q 'RRSIG' zoi.test.zone.signed
		"$B/ldns-verify-zone" zoi.test.zone.signed
		sed 's/192\.0\.2\.2/192.0.2.99/' zoi.test.zone.signed > tampered
		if "$B/ldns-verify-zone" tampered >/dev/null 2>&1; then exit 1; fi
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
