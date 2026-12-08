local version = ZOI.VERSION or "3.135"
-- The same release tarball as core/ca-certificates-mozilla, pinned by the
-- same hash. Mozilla publishes unsigned release tarballs (Arch Linux builds
-- the NSS_3_135_RTM Mercurial tag).
local sha512 =
	"ae1cce026c0052595b851992c012437206ad40e719b6f0b67fb6f8a74eb0aaf60dbfa9d1cbea1ed7828fa211f27edc74018b78049b40e388fe574d415edc89fd"

metadata({
	name = "nss",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Network Security Services",
	website = "https://firefox-source-docs.mozilla.org/security/nss/index.html",
	git = "https://github.com/nss-dev/nss",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mozilla Foundation",
		website = "https://www.mozilla.org",
	},
	bins = {
		"certutil",
		"cmsutil",
		"crlutil",
		"modutil",
		"nss",
		"nss-config",
		"pk12util",
		"shlibsign",
		"signver",
		"ssltap",
		"symkeyutil",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "nss-config" },
		hints = { dnf = "nss-devel", pacman = "nss" },
	},
	tags = { "c", "library", "crypto", "tls" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/nspr",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sqlite",
					"zoi:@core/tar",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		-- As Arch Linux. libnssckbi.so links to p11-kit's trust module.
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/nspr",
			"zoi:@core/p11-kit",
			"zoi:@core/sqlite",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- prepare() runs again for every sub-package in the same build
	-- directory; download and unpack only once.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-prepared") then
		return
	end
	-- The tarball holds the nss tree (Arch Linux's Mercurial checkout) in
	-- its nss/ directory. As Gentoo: the build writes its output to
	-- nss/dist/, and finds the dbm headers there.
	cmd(
		[[
		tag="NSS_$(printf '%s' "$VER" | tr . _)_RTM"
		curl -sSfL --retry 3 --retry-all-errors \
			"https://ftp.mozilla.org/pub/security/nss/releases/$tag/src/nss-$VER.tar.gz" \
			-o "nss-$VER.tar.gz"
		echo "$SHA512  nss-$VER.tar.gz" | sha512sum -c -
		tar -xzf "nss-$VER.tar.gz"
		cd "nss-$VER/nss/coreconf"
		echo 'INCLUDES += -I$(DIST)/include/dbm' >> headers.mk
		sed -e '/CORE_DEPTH/s:SOURCE_PREFIX.*$:SOURCE_PREFIX = $(CORE_DEPTH)/dist:' -i source.mk
		touch "$BUILD_DIR/.zoi-prepared"
	]],
		opts
	)
end

function build()
	-- build() runs again for every sub-package in the same build directory;
	-- the first run builds everything, the later ones have nothing to do.
	if UTILS.FS.exists(BUILD_DIR .. "/.zoi-built") then
		return
	end
	-- NSS's make build, as Gentoo builds it (Arch Linux runs build.sh, which
	-- needs gyp): optimized, 64-bit, with the system NSPR, SQLite and zlib,
	-- libpkix (the default) and no gtests. Arch Linux's root certificate
	-- bundle (its ca-certificates-mozilla split package) is built by
	-- core/ca-certificates-mozilla instead.
	cmd(
		[[
		cd "nss-$VER/nss"
		export BUILD_OPT=1 USE_64=1 NS_USE_GCC=1 CC_IS_GCC=1
		export NSS_USE_SYSTEM_SQLITE=1 USE_SYSTEM_ZLIB=1 ZLIB_LIBS=-lz
		export NSS_ENABLE_WERROR=0 NSS_DISABLE_GTESTS=1 NSS_ALLOW_SSLKEYLOGFILE=1
		export NSDISTMODE=copy FREEBL_NO_DEPEND=1 FREEBL_LOWHASH=1 NSS_SEED_ONLY_DEV_URANDOM=1
		export NSPR_INCLUDE_DIR="$(pkg-config --variable=includedir nspr)"
		export NSPR_LIB_DIR=/usr/lib
		make -C coreconf
		make
		make -C lib/dbm
		touch "$BUILD_DIR/.zoi-built"
	]],
		opts
	)
end

function package()
	-- As Arch Linux's package_nss.
	cmd(
		[[
		cd "nss-$VER"
		nsprver="$(pkg-config --modversion nspr)"
		libdir=/usr/lib
		includedir=/usr/include/nss

		sed nss/pkg/pkg-config/nss.pc.in \
			-e "s,%prefix%,/usr,g" \
			-e "s,%exec_prefix%,\${prefix},g" \
			-e "s,%libdir%,$libdir,g" \
			-e "s,%includedir%,$includedir,g" \
			-e "s,%NSPR_VERSION%,$nsprver,g" \
			-e "s,%NSS_VERSION%,$VER,g" |
			install -Dm644 /dev/stdin "$ROOT$libdir/pkgconfig/nss.pc"

		ln -s nss.pc "$ROOT$libdir/pkgconfig/mozilla-nss.pc"

		obj="$(echo nss/dist/Linux*_OPT.OBJ)"
		install -Dt "$ROOT$libdir" "$obj"/lib/*.so

		{ read vmajor; read vminor; read vpatch; } \
			< <(awk '/#define.*NSS_V(MAJOR|MINOR|PATCH)/ {print $3}' nss/lib/nss/nss.h)

		sed nss/pkg/pkg-config/nss-config.in \
			-e "s,@prefix@,/usr,g" \
			-e "s,@exec_prefix@,/usr,g" \
			-e "s,@libdir@,$libdir,g" \
			-e "s,@includedir@,$includedir,g" \
			-e "s,@MOD_MAJOR_VERSION@,$vmajor,g" \
			-e "s,@MOD_MINOR_VERSION@,$vminor,g" \
			-e "s,@MOD_PATCH_VERSION@,$vpatch,g" |
			install -D /dev/stdin "$ROOT/usr/bin/nss-config"

		install -Dt "$ROOT/usr/bin" \
			"$obj"/bin/{*util,shlibsign,signver,ssltap}

		install -Dt "$ROOT$includedir" -m644 nss/dist/public/nss/*.h

		install -Dt "$ROOT/usr/share/man/man1" -m644 \
			nss/doc/nroff/{*util,signver,ssltap}.1

		# Replace built-in trust with p11-kit connection
		ln -sf pkcs11/p11-kit-trust.so "$ROOT$libdir/libnssckbi.so"
	]],
		opts
	)

	zlicense("nss-" .. version .. "/nss/COPYING")
end

function test()
	-- nss-config reports the release, and certutil creates and lists a
	-- certificate database with the built libraries (softoken and freebl).
	cmd(
		[[
		test -f "$ROOT/usr/lib/libnss3.so"
		test -f "$ROOT/usr/include/nss/nss.h"
		test -L "$ROOT/usr/lib/libnssckbi.so"
		"$ROOT/usr/bin/nss-config" --version | grep -q "^$VER"
		db="$(mktemp -d)"
		LD_LIBRARY_PATH="$ROOT/usr/lib" \
			"$ROOT/usr/bin/certutil" -N -d "sql:$db" --empty-password
		LD_LIBRARY_PATH="$ROOT/usr/lib" \
			"$ROOT/usr/bin/certutil" -L -d "sql:$db"
		test -f "$db/cert9.db"
		rm -r "$db"
	]],
		opts
	)
	return true
end
