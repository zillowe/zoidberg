local version = ZOI.VERSION or "1.9.2"
local sha512 = "a5f9c969a8d0d9359a77ef03614e17876ae237357508ec9525908069f34cf3fd00b1c2a31ca1b67767cf5cd920d1313651d50109769b2a36ad0c21774f03380e"
-- The hash matches Gentoo's Manifest, Fedora's sources and Alpine's
-- APKBUILD (sha512) for the same release tarball.
-- Arch Linux builds the 1.9.2 git tag signed by Willem Toorop
-- (DC34EE5DB2417BCC151E5100E5F8F8212F77A498); the release tarball used here
-- is signed instead with the NLnet Labs releases signing key G2, from
-- keyserver.ubuntu.com, whose fingerprint matches the key Fedora verifies
-- the same tarball with.
local signing_key = "231018690C4D903EF419146AA144323DEAACDF45"

metadata({
	name = "ldns",
	repo = "core",
	version = version,
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libpcap",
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

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "ldns-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://nlnetlabs.nl/downloads/ldns"
		curl -sSfL --retry 3 --retry-all-errors "$base/ldns-$VER.tar.gz" -o "ldns-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/ldns-$VER.tar.gz.asc" -o "ldns-$VER.tar.gz.asc"
		echo "$SHA512  ldns-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd(
		[[
		tar -xf "ldns-$VER.tar.gz"
		cd "ldns-$VER"
		autoreconf -fi
		libtoolize -c --install
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD: drill and the example tools,
	-- with the root zone's trust anchors from dnssec-anchors.
	cmd(
		[[
		cd "ldns-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--localstatedir=/var \
			--disable-rpath \
			--with-drill \
			--with-examples \
			--with-trust-anchor=/etc/trusted-key.key
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "ldns-$VER"
		make DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("ldns-" .. version .. "/LICENSE")
end

function test()
	-- The staged library, not one the build host may have installed.
	cmd([[LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/drill" -v]], opts)
	return true
end
