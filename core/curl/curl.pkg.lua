local version = ZOI.VERSION or "8.23.0"
local sha512 =
	"69cf0feafdc79fbad007cf2fc977b777ce6ccb05d01afd17b5a42f8bedbfcc342fc3a48193faa7f3eafe6800cd7d07948916e8733db1b9de60287ed06219b840"
-- Release signing key (Daniel Stenberg), matches Arch's validpgpkeys.
local signing_key = "27EDEAF22F3ABCEB50DB9A125CC908FDB71E12C2"

metadata({
	name = "curl",
	repo = "core",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "Command line tool and library for transferring data with URLs",
	website = "https://curl.se",
	license = "curl",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Daniel Stenberg and contributors",
		website = "https://curl.se",
	},
	bins = {
		"curl",
		"curl-config",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		compat = {},
		gnutls = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's curl (command and libcurl) stands in.
	compat = {
		commands = { "curl" },
		libs = { "libcurl.so.4" },
		hints = { dnf = "curl", apt = "curl", pacman = "curl", zypper = "curl" },
	},
	-- compat: libcurl without versioned symbols, under the libcurl.so.3 and
	-- older libcurl.so.4.x names, Arch's libcurl-compat.
	-- gnutls: libcurl-gnutls.so.4, libcurl without versioned symbols linked
	-- against GnuTLS, Arch's libcurl-gnutls.
	sub_packages = { "main", "compat", "gnutls" },
	main_subs = { "main" },
	tags = { "c", "cli", "library", "networking", "http" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/brotli",
					"zoi:@core/ca-certificates",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/krb5",
					"zoi:@core/libidn2",
					"zoi:@core/libnghttp2",
					"zoi:@core/libnghttp3",
					"zoi:@core/libngtcp2",
					"zoi:@core/libpsl",
					"zoi:@core/libssh2",
					"zoi:@core/make",
					"zoi:@core/nettle",
					"zoi:@core/openssl",
					"zoi:@core/patchelf",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/brotli",
			"zoi:@core/ca-certificates",
			"zoi:@core/glibc",
			"zoi:@core/krb5",
			"zoi:@core/libidn2",
			"zoi:@core/libnghttp2",
			"zoi:@core/libpsl",
			"zoi:@core/libssh2",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/libnghttp3",
					"zoi:@core/libngtcp2",
					"zoi:@core/openssl",
				},
			},
			compat = {
				required = {
					"zoi:@core/libnghttp3",
					"zoi:@core/libngtcp2",
					"zoi:@core/openssl",
				},
			},
			gnutls = {
				required = {
					"zoi:@core/gnutls",
					"zoi:@core/nettle",
				},
			},
		},
	},
})

local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- prepare() runs again for every sub-package in the same build
	-- directory; download, verify and unpack only once.
	if UTILS.FS.exists(BUILD_DIR .. "/curl-" .. version .. "/.zoi-prepared") then
		return
	end
	local tarball = "curl-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://curl.se/download" \
				"https://github.com/curl/curl/releases/download/curl-$(echo "$VER" | tr . _)"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "curl-$VER.tar.xz"
		fetch "curl-$VER.tar.xz.asc"
		echo "$SHA512  curl-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd(
		[[
		tar -xf "curl-$VER.tar.xz"
		touch "curl-$VER/.zoi-prepared"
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
	-- Features as Arch's curl: GSS-API (krb5), SCP/SFTP (libssh2) and HTTP/3
	-- (ngtcp2 with its OpenSSL QUIC backend + nghttp3), versioned symbols.
	-- LDAP stays disabled as on Arch. Optional libraries Arch does not use
	-- are disabled explicitly so the build host's copies are never linked.
	--
	-- As Arch, libcurl is built twice more without versioned symbols, in
	-- their own build directories: against OpenSSL (compat) and against
	-- GnuTLS (gnutls). Those out-of-tree builds run first, because configure
	-- refuses to build out of tree from a source directory that is already
	-- configured in place, as the main build is.
	cmd(
		[[
		_configure_options=(
			--prefix=/usr
			--mandir=/usr/share/man
			--disable-ldap
			--disable-ldaps
			--disable-manual
			--enable-ipv6
			--enable-threaded-resolver
			--enable-websockets
			--disable-ares
			--with-gssapi
			--with-libssh2
			--without-libssh
			--with-nghttp2
			--without-libgsasl
			--without-libuv
			--with-brotli
			--with-zstd
			--with-zlib
			--with-libidn2
			--with-libpsl
			--with-ca-bundle=/etc/ssl/certs/ca-certificates.crt
		)

		# libcurl-compat
		mkdir -p build-curl-compat
		cd build-curl-compat
		"../curl-$VER/configure" \
			"${_configure_options[@]}" \
			--disable-versioned-symbols \
			--with-nghttp3 \
			--with-ngtcp2 \
			--without-gnutls \
			--with-openssl
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)" -C lib
		patchelf --set-soname libcurl-compat.so.4 ./lib/.libs/libcurl.so
		cd ..

		# libcurl-gnutls. Deviation from Arch: no HTTP/3. Zoidberg's libngtcp2
		# has only the OpenSSL crypto backend, not libngtcp2_crypto_gnutls.
		mkdir -p build-curl-gnutls
		cd build-curl-gnutls
		"../curl-$VER/configure" \
			"${_configure_options[@]}" \
			--disable-versioned-symbols \
			--without-nghttp3 \
			--without-ngtcp2 \
			--with-gnutls \
			--without-openssl
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)" -C lib
		patchelf --set-soname libcurl-gnutls.so.4 ./lib/.libs/libcurl.so
		cd ..

		# curl
		cd "curl-$VER"

		./configure \
			--prefix=/usr \
			--mandir=/usr/share/man \
			--disable-ldap \
			--disable-ldaps \
			--disable-manual \
			--enable-ipv6 \
			--enable-threaded-resolver \
			--enable-websockets \
			--enable-versioned-symbols \
			--disable-ares \
			--with-openssl \
			--without-gnutls \
			--with-gssapi \
			--with-libssh2 \
			--without-libssh \
			--with-nghttp2 \
			--with-nghttp3 \
			--with-ngtcp2 \
			--without-libgsasl \
			--without-libuv \
			--with-brotli \
			--with-zstd \
			--with-zlib \
			--with-libidn2 \
			--with-libpsl \
			--with-ca-bundle=/etc/ssl/certs/ca-certificates.crt

		make -j"$(nproc)"
		touch "$BUILD_DIR/.zoi-built"
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" or sub == "" then
		cmd([[make -C "curl-$VER" DESTDIR="$ROOT" install]], opts)
	elseif sub == "compat" then
		cmd(
			[[
			make -C build-curl-compat/lib DESTDIR="$ROOT" install

			mv "$ROOT"/usr/lib/libcurl{,-compat}.so.4.8.0
			rm "$ROOT"/usr/lib/libcurl.{a,so}*
			rm -f "$ROOT/usr/lib/libcurl.la"
			for version in 3 4.0.0 4.1.0 4.2.0 4.3.0 4.4.0 4.5.0 4.6.0 4.7.0; do
				ln -s libcurl-compat.so.4.8.0 "$ROOT/usr/lib/libcurl.so.$version"
				ln -s libcurl-compat.so.4.8.0 "$ROOT/usr/lib/libcurl-compat.so.$version"
			done
		]],
			opts
		)
	elseif sub == "gnutls" then
		cmd(
			[[
			make -C build-curl-gnutls/lib DESTDIR="$ROOT" install

			mv "$ROOT"/usr/lib/libcurl{,-gnutls}.so.4.8.0
			rm "$ROOT"/usr/lib/libcurl.{a,so}*
			rm -f "$ROOT/usr/lib/libcurl.la"
			ln -s libcurl-gnutls.so.4 "$ROOT/usr/lib/libcurl-gnutls.so"
			for version in 3 4 4.0.0 4.1.0 4.2.0 4.3.0 4.4.0 4.5.0 4.6.0 4.7.0; do
				ln -s libcurl-gnutls.so.4.8.0 "$ROOT/usr/lib/libcurl-gnutls.so.$version"
			done
		]],
			opts
		)
	end
	zlicense("curl-" .. version .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "compat" then
		cmd([[test -f "$ROOT/usr/lib/libcurl-compat.so.4.8.0"]], opts)
	elseif sub == "gnutls" then
		cmd([[test -f "$ROOT/usr/lib/libcurl-gnutls.so.4.8.0"]], opts)
	else
		cmd([[LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/curl" --version]], opts)
	end
	return true
end
