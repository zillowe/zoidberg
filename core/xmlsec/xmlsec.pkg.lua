local version = ZOI.VERSION or "1.3.13"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream's signed release tarball. Arch Linux pins 1.3.13 by sha256 only
-- (and skips the signature, which its tooling could not read); this sha512
-- matches Gentoo's Manifest, whose build checks the same signature.
local sha512 =
	"c843f2b728a89cea8f68763274a6e1bb45b962f63520655f4b420050ed66cc264ebf2b8b77589743ca34f8113f3b658e9b047c268907438c42e1a64da305c005"
-- Aleksey Sanin's release key, from upstream's download page
-- (https://www.aleksey.com/xmlsec/download/aleksey@aleksey.com.gpg), as
-- Arch Linux lists it.
local signing_key = "00FDD6A7DFB81C88F34B9BF0E63ECDEF9E1D829E"

-- Built as Arch Linux builds it: the OpenSSL (default), NSS and GnuTLS
-- crypto back ends, loaded at run time through libltdl, files support,
-- RIPEMD-160 off and upstream's hardening flags (which need
-- _FORTIFY_SOURCE=2 instead of the registry's 3, as Arch adjusts it).

metadata({
	name = "xmlsec",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "XML Security Library: XML Signature and XML Encryption based on libxml2",
	website = "https://www.aleksey.com/xmlsec/",
	git = "https://github.com/lsh123/xmlsec",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aleksey Sanin",
		website = "https://www.aleksey.com/xmlsec/",
	},
	bins = { "xmlsec1" },
	provides = {
		"libxmlsec1.so",
		"libxmlsec1-gnutls.so",
		"libxmlsec1-nss.so",
		"libxmlsec1-openssl.so",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libxmlsec1.so.1", "libxmlsec1-openssl.so.1" },
		hints = { dnf = "xmlsec1", pacman = "xmlsec", apt = "libxmlsec1t64" },
	},
	tags = { "c", "library", "xml", "cryptography", "security" },
	sources = {
		{
			url = {
				"https://www.aleksey.com/xmlsec/download/xmlsec1-" .. version .. ".tar.gz",
				"https://www.aleksey.com/xmlsec/download/older-releases/xmlsec1-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
			-- The detached signature is published as xmlsec1-<version>.sig,
			-- not under the tarball's name plus a suffix.
			sig = {
				"https://www.aleksey.com/xmlsec/download/xmlsec1-" .. version .. ".sig",
				"https://www.aleksey.com/xmlsec/download/older-releases/xmlsec1-" .. version .. ".sig",
			},
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/libtool",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gnutls",
			-- libltdl, which loads the crypto back ends.
			"zoi:@core/libtool",
			"zoi:@core/libxml2",
			"zoi:@core/libxslt",
			"zoi:@core/nspr",
			"zoi:@core/nss",
			"zoi:@core/openssl",
		},
	},
})

local src = "xmlsec1-" .. version

function build()
	sh.run([[
		CFLAGS="$(printf '%s' "${CFLAGS:-}" | sed 's/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2/')"
		export CFLAGS
		cd "$SRC"
		./configure --prefix=/usr \
			--disable-static \
			--enable-files \
			--disable-ripemd160 \
			--enable-hardening \
			--with-default-crypto=openssl \
			--with-openssl \
			--with-nss \
			--with-gnutls \
			--without-gcrypt
	]], { SRC = src })
	autotools.as_needed(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite (XMLDSig and XMLEnc against every back end
	-- built), then the staged xmlsec1 with each back end.
	autotools.check(src)
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		"$ROOT/usr/bin/xmlsec1" --version | grep -F "$VER"
		for c in openssl nss gnutls; do
			"$ROOT/usr/bin/xmlsec1" --list-transforms --crypto "$c" | grep -q 'sha256'
		done
		pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" \
			xmlsec1 xmlsec1-openssl xmlsec1-nss xmlsec1-gnutls
	]],
		{ VER = version }
	)
	return true
end
