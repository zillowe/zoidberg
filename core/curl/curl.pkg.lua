local version = ZOI.VERSION or "8.24.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local sha512 =
	"531973c6eaaa93bb8951c8f8a9e625eead002f729fa4a9cc6dd1d57f11df1f3c4e9f24d6c494e122a876034248dce4817b67c724ac429b44707225afd30da52c"
-- Release signing key (Daniel Stenberg), matches Arch's validpgpkeys.
local signing_key = "27EDEAF22F3ABCEB50DB9A125CC908FDB71E12C2"

-- As Arch Linux builds it: curl and libcurl (OpenSSL, HTTP/2 and HTTP/3,
-- GSS-API, SCP/SFTP, brotli and zstd, IDN and PSL, versioned symbols),
-- with Arch's libcurl-compat and libcurl-gnutls as sub-packages, and
-- upstream's test suite as Arch runs it; also, as Arch, curl's fish and
-- zsh completions, and wcurl (upstream's wrapper that downloads URLs
-- with curl's safe defaults, its manual page included), which Arch ships
-- in its curl package. Rocky Linux's patches are CVE
-- backports to 8.12 (upstream in 8.24) and Red Hat's crypto policy and
-- multilib changes. One package for curl and libcurl, as Arch: a libs and
-- dev split would change what every one of its many dependents installs.

metadata({
	name = "curl",
	repo = "core",
	version = version,
	revision = "4",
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
		"wcurl",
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
		commands = { "curl", "wcurl" },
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
	sources = {
		{
			url = {
				"https://curl.se/download/curl-" .. version .. ".tar.xz",
				"https://github.com/curl/curl/releases/download/curl-"
					.. (version:gsub("%.", "_"))
					.. "/curl-"
					.. version
					.. ".tar.xz",
			},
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
					"zoi:@core/brotli:dev",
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
					-- the test suite's servers
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			-- libcurl.pc requires brotli's .pc files.
			"zoi:@core/brotli:dev",
			"zoi:@core/brotli:libs",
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

local src = "curl-" .. version

function build()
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
	once.run("built", function()
		sh.run(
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
			"../$SRC/configure" \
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

			# libcurl-gnutls. Unlike Arch, no HTTP/3: Zoidberg's libngtcp2 has
			# only the OpenSSL crypto backend, not libngtcp2_crypto_gnutls.
			mkdir -p build-curl-gnutls
			cd build-curl-gnutls
			"../$SRC/configure" \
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
			cd "$SRC"
			./configure \
				"${_configure_options[@]}" \
				--enable-versioned-symbols \
				--with-openssl \
				--without-gnutls \
				--with-nghttp3 \
				--with-ngtcp2 \
				--with-fish-functions-dir=/usr/share/fish/vendor_completions.d/ \
				--with-zsh-functions-dir=/usr/share/zsh/site-functions/
			sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
		-- It names the .la files of libraries that no longer ship theirs.
		sh.run([[rm -f "$ROOT/usr/lib/libcurl.la"]])
	elseif sub == "compat" then
		sh.run([[
			make -C build-curl-compat/lib DESTDIR="$ROOT" install
			mv "$ROOT"/usr/lib/libcurl.so.4.8.0 "$ROOT"/usr/lib/libcurl-compat.so.4.8.0
			rm "$ROOT"/usr/lib/libcurl.so* "$ROOT"/usr/lib/libcurl.a
			rm -f "$ROOT/usr/lib/libcurl.la"
			for version in 3 4.0.0 4.1.0 4.2.0 4.3.0 4.4.0 4.5.0 4.6.0 4.7.0; do
				ln -s libcurl-compat.so.4.8.0 "$ROOT/usr/lib/libcurl.so.$version"
				ln -s libcurl-compat.so.4.8.0 "$ROOT/usr/lib/libcurl-compat.so.$version"
			done
		]])
	elseif sub == "gnutls" then
		sh.run([[
			make -C build-curl-gnutls/lib DESTDIR="$ROOT" install
			mv "$ROOT"/usr/lib/libcurl.so.4.8.0 "$ROOT"/usr/lib/libcurl-gnutls.so.4.8.0
			rm "$ROOT"/usr/lib/libcurl.so* "$ROOT"/usr/lib/libcurl.a
			rm -f "$ROOT/usr/lib/libcurl.la"
			ln -s libcurl-gnutls.so.4 "$ROOT/usr/lib/libcurl-gnutls.so"
			for version in 3 4 4.0.0 4.1.0 4.2.0 4.3.0 4.4.0 4.5.0 4.6.0 4.7.0; do
				ln -s libcurl-gnutls.so.4.8.0 "$ROOT/usr/lib/libcurl-gnutls.so.$version"
			done
		]])
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "main" then
		-- Upstream's test suite as Arch Linux runs it: the tests not marked
		-- flaky, against local servers, all of them reported (-a -p).
		-- Test 433 needs glibc's debugging information (Arch leaves it out
		-- too).
		sh.run([[make -C "$SRC" test-nonflaky TFLAGS="-a -p -j$(nproc) !433"]], { SRC = src })
		-- The staged curl has the features it was built with, and fetches
		-- a local file.
		sh.run(
			[[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			c="$ROOT/usr/bin/curl"
			v="$("$c" --version)"
			printf '%s\n' "$v"
			printf '%s\n' "$v" | grep -F "curl $VER"
			for f in HTTP2 HTTP3 GSS-API IDN PSL brotli zstd libz threadsafe; do
				printf '%s\n' "$v" | grep '^Features:' | grep -qw -- "$f" || { echo "missing feature $f" >&2; exit 1; }
			done
			for p in sftp scp ws wss; do
				printf '%s\n' "$v" | grep '^Protocols:' | grep -qw -- "$p" || { echo "missing protocol $p" >&2; exit 1; }
			done
			printf 'zoi\n' > curl-test.txt
			test "$("$c" -s "file://$PWD/curl-test.txt")" = zoi
			# wcurl, run with the staged curl, saves a URL under the name
			# it is given.
			PATH="$ROOT/usr/bin:$PATH" "$ROOT/usr/bin/wcurl" --version
			PATH="$ROOT/usr/bin:$PATH" "$ROOT/usr/bin/wcurl" -o wcurl-test.txt "file://$PWD/curl-test.txt"
			test "$(cat wcurl-test.txt)" = zoi
			ls "$ROOT"/usr/share/man/man1/wcurl.1* >/dev/null
		]],
			{ VER = version }
		)
	elseif sub == "compat" then
		sh.run([[readelf -d "$ROOT/usr/lib/libcurl-compat.so.4.8.0" | grep -q 'SONAME.*libcurl-compat\.so\.4']])
	elseif sub == "gnutls" then
		sh.run([[
			readelf -d "$ROOT/usr/lib/libcurl-gnutls.so.4.8.0" | grep -q 'SONAME.*libcurl-gnutls\.so\.4'
			readelf -d "$ROOT/usr/lib/libcurl-gnutls.so.4.8.0" | grep -q 'NEEDED.*libgnutls'
		]])
	end
	return true
end
