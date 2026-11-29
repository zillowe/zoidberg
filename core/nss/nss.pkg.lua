local version = ZOI.VERSION or "3.134"
-- The same release tarball as core/ca-certificates-mozilla, pinned by the
-- same hash. Mozilla publishes unsigned release tarballs (Arch Linux builds
-- the NSS_3_134_RTM Mercurial tag).
local sha512 =
	"c615b1fb7be646009c25e1a9d0d1b50833760ad7ff5b717bae58b466937351047841dd4eedb5af3956fdc4c7558276fe969bdde932a0e38869729e124e9677ee"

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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"pacman:base-devel",
					"pacman:curl",
					"pacman:gcc",
					"pacman:gyp",
					-- build.sh runs gyp's ninja output.
					"pacman:ninja",
					"pacman:nspr",
					"pacman:perl",
					"pacman:pkgconf",
					"pacman:python",
					"pacman:sqlite",
					"pacman:tar",
					"pacman:zlib",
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
	-- its nss/ directory; build.sh writes its output to the dist/ beside it.
	cmd(
		[[
		tag="NSS_$(printf '%s' "$VER" | tr . _)_RTM"
		curl -sSfL --retry 3 --retry-all-errors \
			"https://ftp.mozilla.org/pub/security/nss/releases/$tag/src/nss-$VER.tar.gz" \
			-o "nss-$VER.tar.gz"
		echo "$SHA512  nss-$VER.tar.gz" | sha512sum -c -
		tar -xzf "nss-$VER.tar.gz"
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
	-- Options follow Arch Linux's PKGBUILD. Arch Linux's root certificate
	-- bundle (its ca-certificates-mozilla split package) is built by
	-- core/ca-certificates-mozilla instead.
	cmd(
		[[
		cd "nss-$VER/nss"
		./build.sh \
			--disable-tests \
			--enable-libpkix \
			--opt \
			--system-nspr \
			--system-sqlite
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

		install -Dt "$ROOT$libdir" dist/Release/lib/*.so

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
			dist/Release/bin/{*util,nss,shlibsign,signver,ssltap}

		install -Dt "$ROOT$includedir" -m644 dist/public/nss/*.h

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
