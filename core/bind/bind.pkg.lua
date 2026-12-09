local version = ZOI.VERSION or "9.20.31"
-- sha512 computed from the downloaded release, whose signature gpg
-- verified with Michał Kępień's key below (no distribution publishes a
-- sha512 of 9.20.31 yet; Arch Linux builds the git tag).
local sha512 = "8f2f8b635da33b79f94dda5ae374402718e5edcbbdd7a0cfbd1ff04102073e0cf6d993379d66707e990b954de3d75512869bab8bd003e47f2267ffd45f7bab4b"
-- ISC's code-signing keys (Michał Kępień, Michal Nowak), the ones Arch
-- Linux lists, from ISC's keyblock (https://www.isc.org/docs/isc-keyblock.asc,
-- fingerprints on https://www.isc.org/pgpkey/). Releases are signed by
-- either.
local signing_keys = {
	"706B6C28620E76F91D11F7DF510A642A06C52CEC",
	"D99CCEAF879747014F038D63182E23579462EFAA",
}

-- Arch Linux ships BIND as one package. Here `main` is the name server and
-- its administration tools, `tools` the DNS client tools (dig, host,
-- nslookup, delv, nsupdate, mdig; Arch's former bind-tools, Debian's
-- bind9-dnsutils), so they can be installed without the server, and `libs`
-- the BIND libraries both use (their names carry the BIND version) with
-- their headers. Installing `bind` installs the server and the tools.
metadata({
	name = "bind",
	repo = "core",
	version = version,
	revision = "1",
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
	bins = {
		"arpaname",
		"ddns-confgen",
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
		"named",
		"named-checkconf",
		"named-checkzone",
		"named-compilezone",
		"named-journalprint",
		"named-nzd2nzf",
		"named-rrchecker",
		"nsec3hash",
		"rndc",
		"rndc-confgen",
		"tsig-keygen",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		tools = { "delv", "dig", "host", "mdig", "nslookup", "nsupdate" },
		libs = {},
	},
	sub_provides = {
		main = { "dns-server" },
		tools = { "dnsutils" },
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
			hints = { dnf = "bind-utils", pacman = "bind" },
		},
	},
	sub_packages = { "main", "tools", "libs" },
	main_subs = { "main", "tools" },
	sub_backup = {
		main = {
			"${usrroot}/etc/named.conf",
			"${usrroot}/var/named/127.0.0.zone",
			"${usrroot}/var/named/localhost.zone",
			"${usrroot}/var/named/localhost.ip6.zone",
		},
	},
	tags = { "c", "daemon", "cli", "dns", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/jemalloc",
					"zoi:@core/json-c",
					-- GSS-API (TSIG with Kerberos), found through krb5-config.
					"zoi:@core/krb5",
					"zoi:@core/libcap",
					"zoi:@core/libedit",
					"zoi:@core/libidn2",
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
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/bind:libs",
					"zoi:@core/dnssec-anchors",
					"zoi:@core/glibc",
					"zoi:@core/jemalloc",
					"zoi:@core/json-c",
					"zoi:@core/krb5",
					"zoi:@core/libcap",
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
					"zoi:@core/openssl",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/jemalloc",
					"zoi:@core/json-c",
					"zoi:@core/krb5",
					"zoi:@core/libnghttp2",
					"zoi:@core/liburcu",
					"zoi:@core/libuv",
					"zoi:@core/libxml2",
					"zoi:@core/lmdb",
					"zoi:@core/openssl",
					"zoi:@core/zlib",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

-- The client tools, and the BIND libraries with their headers (the
-- remaining files are the main sub-package).
local tools_files = [[
	usr/bin/delv
	usr/bin/dig
	usr/bin/host
	usr/bin/mdig
	usr/bin/nslookup
	usr/bin/nsupdate
	usr/share/man/man1/delv.1
	usr/share/man/man1/dig.1
	usr/share/man/man1/host.1
	usr/share/man/man1/mdig.1
	usr/share/man/man1/nslookup.1
	usr/share/man/man1/nsupdate.1
]]
local libs_files = [[
	usr/include
	usr/lib/libdns*.so
	usr/lib/libisc*.so
	usr/lib/libisccc*.so
	usr/lib/libisccfg*.so
	usr/lib/libns*.so
]]

function prepare()
	local tarball = "bind-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://downloads.isc.org/isc/bind9/$VER" \
				"https://ftp.isc.org/isc/bind9/$VER"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "bind-$VER.tar.xz"
		fetch "bind-$VER.tar.xz.asc"
		echo "$SHA512  bind-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local verified = false
	for _, fpr in ipairs(signing_keys) do
		local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. fpr .. ".asc"
		if verifySignature(tarball, tarball .. ".asc", key) then
			verified = true
			break
		end
	end
	if not verified then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "bind-$VER.tar.xz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (which builds the git tag and so
	-- runs autoreconf; the release tarball ships its configure and the
	-- manual pages), except: GeoIP2 ACLs are disabled (Zoidberg has no
	-- libmaxminddb), and --enable-full-report, which 9.20's configure no
	-- longer has, is left out. Line editing in nsupdate and nslookup uses
	-- libedit. As Arch, the test suite is not run: the system tests need
	-- root and the unit tests need cmocka, which Zoidberg does not have.
	cmd(
		[[
		cd "bind-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--sbindir=/usr/bin \
			--localstatedir=/var \
			--disable-static \
			--enable-fixed-rrset \
			--disable-geoip \
			--with-openssl \
			--with-libidn2 \
			--with-json-c \
			--with-libxml2 \
			--with-lmdb \
			--with-readline=libedit
		make
	]],
		opts
	)
end

-- Installs BIND into a scratch root ($TMP_DIR).
local install_script = [[
	TMP_DIR="$(mktemp -d)"
	make -C "bind-$VER" DESTDIR="$TMP_DIR" install >&2
	# Libtool archives are not shipped (as with Arch's !libtool).
	find "$TMP_DIR/usr/lib" -name '*.la' -delete
]]

function package(args)
	local sub = (args and args.sub) or "main"
	local env = { TOOLS_FILES = tools_files, LIBS_FILES = libs_files }
	for k, v in pairs(opts.env) do
		env[k] = v
	end
	local sub_opts = { check = true, env = env }

	-- Install into a scratch root and keep the files of this sub-package,
	-- so each sub-package can be built on its own.
	if sub == "main" or sub == "" then
		cmd(
			install_script
				.. [[
			cd "$TMP_DIR"
			for f in $TOOLS_FILES $LIBS_FILES; do
				rm -rf $f
			done
			mkdir -p "$ROOT"
			cp -a . "$ROOT/"
			cd /
			rm -rf "$TMP_DIR"

			# As Arch Linux: the systemd unit, the named user (UID/GID 40)
			# and its runtime directory, a configuration serving localhost,
			# and its zones. Ownership by the named group is applied by the
			# tmpfiles rules.
			files="$PKGLUADIR/files"
			install -Dm644 "$files/bind.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/bind.conf"
			install -Dm644 "$files/bind.sysusers" "$ROOT/usr/lib/sysusers.d/bind.conf"
			install -Dm644 "$files/named.service" "$ROOT/usr/lib/systemd/system/named.service"
			install -Dm640 "$files/named.conf" "$ROOT/etc/named.conf"
			install -dm770 "$ROOT/var/named"
			install -m640 "$files/localhost.zone" "$files/localhost.ip6.zone" \
				"$files/127.0.0.zone" "$ROOT/var/named/"
			# Empty directories (as Arch's !emptydirs).
			find "$ROOT" -mindepth 1 -type d -empty \
				-not -path "$ROOT/var/named" -delete
		]],
			sub_opts
		)
	elseif sub == "tools" or sub == "libs" then
		env.FILES = (sub == "tools") and tools_files or libs_files
		cmd(
			install_script
				.. [[
			cd "$TMP_DIR"
			for f in $FILES; do
				for match in $f; do
					[ -e "$match" ] || [ -L "$match" ] || continue
					mkdir -p "$ROOT/$(dirname "$match")"
					cp -a "$match" "$ROOT/$match"
				done
			done
			cd /
			rm -rf "$TMP_DIR"
		]],
			sub_opts
		)
	end

	-- Every sub-package carries the license.
	zlicense("bind-" .. version .. "/LICENSE")
	zlicense("bind-" .. version .. "/COPYRIGHT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "libs" then
		cmd(
			[[
			test -e "$ROOT/usr/lib/libisc-$VER.so"
			test -e "$ROOT/usr/lib/libdns-$VER.so"
			test -e "$ROOT/usr/lib/libisccfg-$VER.so"
			test -f "$ROOT/usr/include/isc/result.h"
		]],
			opts
		)
	else
		-- The BIND libraries are the libs sub-package; take them from the
		-- build tree.
		local script = [[
			src="$PWD/bind-$VER/lib"
			export LD_LIBRARY_PATH="$src/isc/.libs:$src/dns/.libs:$src/ns/.libs:$src/isccc/.libs:$src/isccfg/.libs"
		]]
		if sub == "tools" then
			script = script
				.. [[
			"$ROOT/usr/bin/dig" -v 2>&1 | grep -qF "DiG $VER"
			"$ROOT/usr/bin/delv" -v 2>&1 | grep -qF "delv $VER"
			test -x "$ROOT/usr/bin/host"
			test -x "$ROOT/usr/bin/nslookup"
		]]
		else
			script = script
				.. [[
			"$ROOT/usr/bin/named" -v | grep -qF "BIND $VER"
			# The shipped configuration parses (zones are not loaded). It names
			# /var/named, so a copy pointing into the package root is checked.
			sed 's|"/var/named"|"'"$ROOT"'/var/named"|' "$ROOT/etc/named.conf" >named-check.conf
			"$ROOT/usr/bin/named-checkconf" named-check.conf
			rm named-check.conf
			"$ROOT/usr/bin/named-checkzone" localhost "$ROOT/var/named/localhost.zone"
		]]
		end
		cmd(script, opts)
	end
	return true
end
