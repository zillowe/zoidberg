local version = ZOI.VERSION or "9.20.32"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Gentoo's Manifest, and gpg verified the release's
-- signature with Michal Nowak's key below.
local sha512 =
	"a0527cf7b149ce9ec3d9543b328732f3e8c5856b3bd082b3fcbea309dd120efe18d97572e41a0d3939daac92714d9984d83a317d60d042d167aeb954c0ec926a"
-- ISC's code-signing keys (Michał Kępień, Michal Nowak), the ones Arch
-- Linux lists, from ISC's keyblock (https://www.isc.org/docs/isc-keyblock.asc,
-- fingerprints on https://www.isc.org/pgpkey/). Releases are signed by
-- either.
local signing_keys = {
	"706B6C28620E76F91D11F7DF510A642A06C52CEC",
	"D99CCEAF879747014F038D63182E23579462EFAA",
}

-- As Arch Linux builds it (its options, systemd unit, named user, and a
-- configuration serving localhost with its zones, in files/), split as
-- Rocky Linux splits it:
--   main:   named, rndc, named-checkconf and the server's other tools, its
--           filter plugins, unit, user and configuration (Rocky's bind)
--   tools:  the client and zone tools: dig, host, nslookup, delv,
--           nsupdate, named-checkzone, tsig-keygen, ... (Rocky's
--           bind-utils, Arch's former bind-tools, Debian's bind9-dnsutils)
--   dnssec: the dnssec-* key and zone signing tools (bind-dnssec-utils)
--   libs:   the BIND libraries both use, named after the BIND version
--   dev:    their headers and unversioned links (bind-devel)
-- Installing `bind` installs the server, tools and dnssec, as Arch's one
-- package. Rocky Linux's patches are backports to 9.18 (in 9.20 already)
-- and Red Hat's own (PKCS#11, chroot, its documentation); not taken.

metadata({
	name = "bind",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "A complete, highly portable implementation of the DNS protocol",
	website = "https://www.isc.org/bind/",
	git = "https://gitlab.isc.org/isc-projects/bind9",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Internet Systems Consortium",
		website = "https://www.isc.org/",
	},
	sub_packages = { "main", "tools", "dnssec", "libs", "dev" },
	main_subs = { "main", "tools", "dnssec" },
	sub_bins = {
		main = {
			"mdig",
			"named",
			"named-checkconf",
			"named-journalprint",
			"named-rrchecker",
			"rndc",
			"rndc-confgen",
		},
		tools = {
			"arpaname",
			"ddns-confgen",
			"delv",
			"dig",
			"host",
			"named-checkzone",
			"named-compilezone",
			"named-nzd2nzf",
			"nsec3hash",
			"nslookup",
			"nsupdate",
			"tsig-keygen",
		},
		dnssec = {
			"dnssec-cds",
			"dnssec-dsfromkey",
			"dnssec-importkey",
			"dnssec-keyfromlabel",
			"dnssec-keygen",
			"dnssec-ksr",
			"dnssec-revoke",
			"dnssec-settime",
			"dnssec-signzone",
			"dnssec-verify",
		},
		libs = {},
		dev = {},
	},
	sub_provides = {
		main = { "dns-server" },
		tools = { "dnsutils" },
		dnssec = {},
		libs = {},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "named" },
			hints = { dnf = "bind", pacman = "bind" },
		},
		tools = {
			commands = { "dig" },
			hints = { dnf = "bind-utils", pacman = "bind", apt = "bind9-dnsutils" },
		},
		dnssec = {
			commands = { "dnssec-keygen" },
			hints = { dnf = "bind-dnssec-utils", pacman = "bind", apt = "bind9-utils" },
		},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/named.conf",
			"${usrroot}/var/named/127.0.0.zone",
			"${usrroot}/var/named/localhost.zone",
			"${usrroot}/var/named/localhost.ip6.zone",
		},
		tools = {},
		dnssec = {},
		libs = {},
		dev = {},
	},
	tags = { "c", "daemon", "cli", "dns", "networking" },
	sources = {
		{
			url = {
				"https://downloads.isc.org/isc/bind9/" .. version .. "/bind-" .. version .. ".tar.xz",
				"https://ftp.isc.org/isc/bind9/" .. version .. "/bind-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the unit tests
					"zoi:@core/cmocka",
					"zoi:@core/gcc",
					"zoi:@core/jemalloc",
					"zoi:@core/json-c",
					-- GSS-API (TSIG with Kerberos), found through krb5-config.
					"zoi:@core/krb5",
					"zoi:@core/libcap",
					"zoi:@core/libedit",
					"zoi:@core/libidn2",
					-- GeoIP2 ACLs.
					"zoi:@core/libmaxminddb",
					"zoi:@core/libnghttp2",
					"zoi:@core/liburcu",
					"zoi:@core/libuv",
					"zoi:@core/libxml2",
					"zoi:@core/lmdb",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@core/zlib",
				},
			},
		},
	},
	test = {
		required = {
			-- The shipped named.conf includes it.
			"zoi:@core/crypto-policies:main",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/bind:libs",
					-- named.conf includes its policy, and named does not start
					-- when an included file is missing.
					"zoi:@core/crypto-policies:main",
					"zoi:@core/dnssec-anchors",
					"zoi:@core/glibc",
					"zoi:@core/jemalloc",
					"zoi:@core/json-c",
					"zoi:@core/krb5",
					"zoi:@core/libcap",
					"zoi:@core/libmaxminddb",
					"zoi:@core/libnghttp2",
					"zoi:@core/liburcu",
					"zoi:@core/libuv",
					"zoi:@core/libxml2",
					"zoi:@core/lmdb",
					"zoi:@core/openssl",
					"zoi:@core/zlib",
				},
			},
			tools = {
				required = {
					"zoi:@core/bind:libs",
					"zoi:@core/glibc",
					"zoi:@core/jemalloc",
					"zoi:@core/krb5",
					"zoi:@core/libedit",
					"zoi:@core/libidn2",
					"zoi:@core/libnghttp2",
					"zoi:@core/liburcu",
					"zoi:@core/libuv",
					-- named-nzd2nzf reads named's LMDB zone database.
					"zoi:@core/lmdb",
					"zoi:@core/openssl",
				},
			},
			dnssec = {
				required = {
					"zoi:@core/bind:libs",
					"zoi:@core/glibc",
					"zoi:@core/jemalloc",
					"zoi:@core/liburcu",
					"zoi:@core/libuv",
					"zoi:@core/openssl",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/jemalloc",
					"zoi:@core/json-c",
					"zoi:@core/krb5",
					-- libdns's GeoIP2 ACLs.
					"zoi:@core/libmaxminddb",
					"zoi:@core/libnghttp2",
					"zoi:@core/liburcu",
					"zoi:@core/libuv",
					"zoi:@core/libxml2",
					"zoi:@core/lmdb",
					"zoi:@core/openssl",
					"zoi:@core/zlib",
				},
			},
			dev = {
				required = {
					"zoi:@core/bind:libs",
				},
			},
		},
	},
})

service({
	units = {
		systemd = { "named.service" },
	},
})

local src = "bind-" .. version

-- The files of each sub-package other than main (which keeps the rest),
-- as Rocky Linux's %files lists them.
local tools_files = {
	"usr/bin/arpaname",
	"usr/bin/ddns-confgen",
	"usr/bin/delv",
	"usr/bin/dig",
	"usr/bin/host",
	"usr/bin/named-checkzone",
	"usr/bin/named-compilezone",
	"usr/bin/named-nzd2nzf",
	"usr/bin/nsec3hash",
	"usr/bin/nslookup",
	"usr/bin/nsupdate",
	"usr/bin/tsig-keygen",
	"usr/share/man/man1/arpaname.1",
	"usr/share/man/man1/delv.1",
	"usr/share/man/man1/dig.1",
	"usr/share/man/man1/host.1",
	"usr/share/man/man1/named-checkzone.1",
	"usr/share/man/man1/named-compilezone.1",
	"usr/share/man/man1/named-nzd2nzf.1",
	"usr/share/man/man1/nsec3hash.1",
	"usr/share/man/man1/nslookup.1",
	"usr/share/man/man1/nsupdate.1",
	"usr/share/man/man8/ddns-confgen.8",
	"usr/share/man/man8/tsig-keygen.8",
}
local dnssec_files = {
	"usr/bin/dnssec-*",
	"usr/share/man/man1/dnssec-*.1",
}
local libs_files = {
	"usr/lib/lib*-" .. version .. ".so",
}
local dev_files = {
	"usr/include",
	"usr/lib/libdns.so",
	"usr/lib/libisc.so",
	"usr/lib/libisccc.so",
	"usr/lib/libisccfg.so",
	"usr/lib/libns.so",
}

function build()
	once.run("built", function()
		-- Arch Linux's options (it builds the git tag and so runs
		-- autoreconf; the release tarball ships its configure and the
		-- manual pages), with GeoIP2 ACLs (libmaxminddb; no databases are
		-- packaged, see libmaxminddb). Arch's -DDIG_SIGCHASE no longer does
		-- anything. The optional libraries are asked for by name, so a
		-- missing one fails configure instead of leaving its feature out
		-- (jemalloc and GSS-API as Rocky Linux). Line editing in nsupdate
		-- and nslookup uses libedit. The unit tests are built with cmocka
		-- (asked for by name too), as Rocky Linux builds them.
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--sbindir=/usr/bin",
			"--localstatedir=/var",
			"--disable-static",
			"--enable-fixed-rrset",
			"--enable-full-report",
			"--enable-geoip",
			"--with-maxminddb",
			"--with-openssl",
			"--with-gssapi=yes",
			"--with-jemalloc=yes",
			"--with-libidn2",
			"--with-json-c",
			"--with-libxml2",
			"--with-lmdb",
			"--with-zlib",
			"--with-readline=libedit",
			"--with-cmocka=yes",
		})
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files. No libtool
	-- archives (as Arch's !libtool).
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])

	if sub == "main" then
		files.remove(tools_files)
		files.remove(dnssec_files)
		files.remove(libs_files)
		files.remove(dev_files)
		-- As Arch Linux: the systemd unit, the named user (UID/GID 40) and
		-- its runtime directory, a configuration serving localhost, and its
		-- zones. Ownership by the named group is applied by the tmpfiles
		-- rules (the group exists only on the target system).
		sh.run([[
			files="$PKGLUADIR/files"
			install -Dm644 "$files/bind.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/bind.conf"
			install -Dm644 "$files/bind.sysusers" "$ROOT/usr/lib/sysusers.d/bind.conf"
			install -Dm644 "$files/named.service" "$ROOT/usr/lib/systemd/system/named.service"
			install -Dm640 "$files/named.conf" "$ROOT/etc/named.conf"
			install -dm770 "$ROOT/var/named"
			install -m640 "$files/localhost.zone" "$files/localhost.ip6.zone" \
				"$files/127.0.0.zone" "$ROOT/var/named/"
			# Empty directories (as Arch's !emptydirs).
			find "$ROOT" -mindepth 1 -type d -empty -not -path "$ROOT/var/named" -delete
		]])
	elseif sub == "tools" then
		files.keep(tools_files)
	elseif sub == "dnssec" then
		files.keep(dnssec_files)
	elseif sub == "libs" then
		files.keep(libs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/COPYRIGHT")
end

-- Unit tests expected to fail in Zoidberg's build sandbox, each with the
-- reason, as "<library>/<test>" (tests/isc/udp_test is "isc/udp_test").
local known_unit_failures = {}

function test(args)
	local sub = (args and args.sub) or "main"
	-- The staged programs run with the BIND libraries of the build tree
	-- (the libs sub-package).
	local libpath = [[
		lib="$PWD/$SRC/lib"
		export LD_LIBRARY_PATH="$lib/isc/.libs:$lib/dns/.libs:$lib/ns/.libs:$lib/isccc/.libs:$lib/isccfg/.libs"
	]]
	local env = { SRC = src, VER = version }
	if sub == "main" then
		-- Upstream's unit tests (cmocka), as Rocky Linux runs them (make
		-- unit); the system tests need root and configured test addresses
		-- and do not run (Rocky Linux and Arch Linux leave them out too).
		-- Failures listed in known_unit_failures (with their reasons) are
		-- allowed, any other fails the build, and so does a suite that did
		-- not run.
		sh.run(
			[[
			make -C "$SRC" -k -j"$(nproc)" unit || true
			printf '%s\n' "$KNOWN" > known-unit-failures.txt
			trs="$(find "$SRC/tests" -name '*.trs' | sort)"
			if [ "$(printf '%s\n' "$trs" | grep -c .)" -lt 90 ]; then
				echo "The unit tests did not run (cmocka missing?)." >&2
				exit 1
			fi
			status=0
			for t in $trs; do
				result="$(sed -n 's/^:test-result: //p' "$t")"
				name="${t#"$SRC/tests/"}"
				name="${name%.trs}"
				case "$result" in
					PASS | SKIP | XFAIL) ;;
					*)
						if ! grep -qxF "$name" known-unit-failures.txt; then
							echo "unit test $name: $result" >&2
							cat "${t%.trs}.log" >&2 || true
							status=1
						fi
						;;
				esac
			done
			exit "$status"
		]],
			{ SRC = src, KNOWN = table.concat(known_unit_failures, "\n") }
		)
		-- named reports its version and GSS-API support, and the shipped
		-- configuration and zones load: named serves them on a loopback
		-- port (unprivileged, as this user) and the built dig asks it. The
		-- policy is read where crypto-policies ships it: its hook makes the
		-- link in /etc, and a build environment may have skipped that (no
		-- shell yet).
		sh.run(
			libpath
				.. [[
			named="$ROOT/usr/bin/named"
			"$named" -v | grep -F "BIND $VER"
			"$named" -V | grep -F 'TKEY mode 3 support (GSS-API): yes'
			"$named" -V | grep -F 'linked to maxminddb version'

			w="$(mktemp -d "$PWD/named-test.XXXXXX")"
			cp "$ROOT"/var/named/*.zone "$w/"
			policy=/etc/crypto-policies/back-ends/bind.config
			grep -qF "include \"$policy\";" "$ROOT/etc/named.conf"
			sed -e "s|\"/var/named\"|\"$w\"|" \
				-e "s|\"$policy\"|\"/usr/share/crypto-policies/DEFAULT/bind.txt\"|" \
				-e "s|\"/run/named/named.pid\"|\"$w/named.pid\"|" \
				-e "s|^options {|options {\n    session-keyfile \"$w/session.key\";\n    listen-on { 127.0.0.1; };\n    listen-on-v6 { none; };|" \
				"$ROOT/etc/named.conf" > "$w/named.conf"
			echo 'controls { };' >> "$w/named.conf"
			"$ROOT/usr/bin/named-checkconf" -z "$w/named.conf"

			port=53530
			"$named" -g -4 -p "$port" -c "$w/named.conf" > "$w/named.log" 2>&1 &
			pid=$!
			dig="$SRC/bin/dig/dig"
			answer=
			for _ in $(seq 30); do
				answer="$("$dig" +short +tries=1 +time=1 -p "$port" @127.0.0.1 localhost A || true)"
				[ "$answer" = 127.0.0.1 ] && break
				sleep 1
			done
			ptr="$("$dig" +short +tries=1 +time=2 -p "$port" @127.0.0.1 -x 127.0.0.1 || true)"
			kill "$pid"
			wait "$pid" || true
			if [ "$answer" != 127.0.0.1 ] || [ "$ptr" != localhost. ]; then
				echo "named did not answer as configured (A: '$answer', PTR: '$ptr'):" >&2
				cat "$w/named.log" >&2
				exit 1
			fi
			rm -rf "$w"
		]],
			env
		)
	elseif sub == "tools" then
		-- Versions, then answers known without a network: the reverse name
		-- of an address, RFC 5155's NSEC3 example hash, a TSIG key, and the
		-- localhost zone of the main package checked and compiled.
		sh.run(
			libpath
				.. [[
			b="$ROOT/usr/bin"
			"$b/dig" -v 2>&1 | grep -F "DiG $VER"
			"$b/delv" -v 2>&1 | grep -F "delv $VER"
			"$b/host" -V 2>&1 | grep -F "$VER"
			test "$("$b/arpaname" 127.0.0.1)" = 1.0.0.127.IN-ADDR.ARPA
			"$b/nsec3hash" AABBCCDD 1 12 example | grep -i '^0p9mhaveqvm6t7vbl5lop2u3t2rp3tom '
			"$b/tsig-keygen" -a hmac-sha256 zoi-test | grep -F 'key "zoi-test" {'
			zone="$PKGLUADIR/files/localhost.zone"
			"$b/named-checkzone" localhost "$zone"
			"$b/named-compilezone" -o - localhost "$zone" |
				awk '$1 == "localhost." && $3 == "IN" && $4 == "A" && $5 == "127.0.0.1" { ok = 1 } END { exit !ok }'
		]],
			env
		)
	elseif sub == "dnssec" then
		-- Keys made for the localhost zone sign it, the signed zone
		-- verifies, and the key-signing key gives a DS record.
		sh.run(
			libpath
				.. [[
			b="$ROOT/usr/bin"
			w="$(mktemp -d "$PWD/dnssec-test.XXXXXX")"
			cp "$PKGLUADIR/files/localhost.zone" "$w/"
			cd "$w"
			"$b/dnssec-keygen" -q -K . -a ECDSAP256SHA256 localhost
			"$b/dnssec-keygen" -q -K . -a ECDSAP256SHA256 -f KSK localhost
			"$b/dnssec-signzone" -S -K . -o localhost -f signed.zone localhost.zone
			grep -q RRSIG signed.zone
			"$b/dnssec-verify" -o localhost signed.zone
			ksk="$(grep -l 'key-signing key' Klocalhost.*.key)"
			"$b/dnssec-dsfromkey" -a SHA-256 "$ksk" | grep -F 'localhost. IN DS'
			cd - >/dev/null
			rm -rf "$w"
		]],
			env
		)
	elseif sub == "libs" then
		sh.run(
			[[
			for l in isc dns ns isccc isccfg; do
				test -f "$ROOT/usr/lib/lib$l-$VER.so"
			done
		]],
			env
		)
	elseif sub == "dev" then
		-- A program builds against the headers and the library's link.
		sh.run(
			libpath
				.. [[
			test -L "$ROOT/usr/lib/libisc.so"
			cat > bind-test.c <<'C'
#include <stdio.h>
#include <isc/result.h>
int main(void)
{
	puts(isc_result_totext(ISC_R_NOTFOUND));
	return 0;
}
C
			gcc -I"$ROOT/usr/include" bind-test.c -o bind-test -L"$lib/isc/.libs" -lisc
			test "$(./bind-test)" = "not found"
		]],
			env
		)
	end
	return true
end
