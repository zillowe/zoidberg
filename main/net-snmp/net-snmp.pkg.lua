local version = ZOI.VERSION or "5.9.5.2"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge); the hash matches Alpine Linux's
-- APKBUILD and Fedora's sources file (sha512). Arch Linux builds the git tag
-- (signed by the Net-SNMP administrators), which needs a checkout.
local sha512 =
	"c320c90e01377651fdff3aa9c373b9013f142fab23810d821174e546716ef2fa6499a805728710c67ca7fe238679111df392754c24ea4e01768faa5535ac7db2"

-- The SNMP agent, tools and libraries (SANE and hplip find network printers
-- and scanners with libnetsnmp; CUPS's snmp backend), built as Arch Linux
-- builds them: Arch's two patches (patches/: linking the tools with the
-- libraries they use, no mail sender in checkbandwidth), Blumenthal AES,
-- IPv6, UCD-SNMP compatibility, SNMPv3 by default, the host, ipfwacc,
-- diskio, tunnel, dlmod and lm_sensors MIB modules, the Perl and Python
-- modules and Arch's units (files/). The release tarball's configure is used
-- (Arch regenerates it only because it builds from git). Split into:
--   main: snmpd, snmptrapd, the snmp* tools, MIBs, the Perl and Python
--         modules and the units
--   libs: libnetsnmp.so.45 and the agent, helper, MIB and trapd libraries
--   dev:  the headers, .so links and net-snmp-config

metadata({
	name = "net-snmp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "SNMP v1, v2c and v3 agent, tools and libraries for IPv4 and IPv6",
	website = "http://www.net-snmp.org/",
	git = "https://github.com/net-snmp/net-snmp",
	license = "MIT-CMU AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Net-SNMP project",
		website = "http://www.net-snmp.org/",
	},
	sub_packages = { "main", "libs", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "snmpd", "snmptrapd", "snmpget", "snmpset", "snmpwalk", "snmpbulkwalk", "snmptranslate" },
		libs = {},
		dev = { "net-snmp-config" },
	},
	sub_provides = {
		main = {},
		libs = {
			"libnetsnmp.so",
			"libnetsnmpagent.so",
			"libnetsnmphelpers.so",
			"libnetsnmpmibs.so",
			"libnetsnmptrapd.so",
		},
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
			commands = { "snmpwalk" },
			hints = { dnf = "net-snmp-utils", pacman = "net-snmp", apt = "snmp" },
		},
		libs = {
			libs = { "libnetsnmp.so.45" },
			hints = { dnf = "net-snmp-libs", pacman = "net-snmp", apt = "libsnmp40t64" },
		},
	},
	tags = { "c", "daemon", "cli", "snmp", "network", "library" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/net-snmp/net-snmp-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/6c/net-snmp-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libnsl",
					"zoi:@core/libpcap",
					"zoi:@core/lm_sensors",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pciutils",
					"zoi:@core/pcre2",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libnsl",
					"zoi:@core/libpcap",
					"zoi:@core/lm_sensors",
					"zoi:@core/openssl",
					"zoi:@core/pciutils",
					"zoi:@core/pcre2",
					"zoi:@core/perl",
					"zoi:@core/systemd",
					"zoi:@main/net-snmp:libs",
				},
				optional = {
					"zoi:@core/perl/term-readkey:for snmpcheck",
					"zoi:@core/python:for the Python modules",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libnsl",
					"zoi:@core/libpcap",
					"zoi:@core/lm_sensors",
					"zoi:@core/openssl",
					"zoi:@core/pciutils",
					"zoi:@core/pcre2",
					"zoi:@core/perl",
				},
			},
			dev = {
				required = {
					"zoi:@main/net-snmp:libs",
				},
			},
		},
	},
})

-- The agent; snmptrapd.service, which receives traps, is separate.
service({
	units = {
		systemd = { "snmpd.service" },
	},
})

local src = "net-snmp-" .. version
local split = {
	libs = { "usr/lib/libnetsnmp*.so.*" },
	dev = {
		"usr/include",
		"usr/lib/libnetsnmp.so",
		"usr/lib/libnetsnmpagent.so",
		"usr/lib/libnetsnmphelpers.so",
		"usr/lib/libnetsnmpmibs.so",
		"usr/lib/libnetsnmptrapd.so",
		"usr/lib/pkgconfig",
		"usr/bin/net-snmp-config",
		"usr/share/man/man1/net-snmp-config.1*",
		"usr/share/man/man3",
	},
}

function prepare()
	once.run("patched", function()
		sh.run(
			[[
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/net-snmp-5.9.5.2-under-linking.patch"
			patch -Np1 -i "$PKGLUADIR/patches/net-snmp-remove-mail-sender.patch"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure \
				--prefix=/usr \
				--sysconfdir=/etc \
				--sbindir=/usr/bin \
				--mandir=/usr/share/man \
				--disable-static \
				--enable-blumenthal-aes \
				--enable-ipv6 \
				--enable-ucd-snmp-compatibility \
				--with-python-modules \
				--with-default-snmp-version=3 \
				--with-sys-contact=root@localhost \
				--with-sys-location=Unknown \
				--with-logfile=/var/log/snmpd.log \
				--with-mib-modules='host misc/ipfwacc ucd-snmp/diskio tunnel ucd-snmp/dlmod ucd-snmp/lmsensorsMib' \
				--with-persistent-directory=/var/net-snmp
			# As Arch Linux: one job (the Perl and Python modules race).
			make NETSNMP_DONT_CHECK_VERSION=1
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run(
		[[
		cd "$SRC"
		# As Arch Linux: the Python modules into the staged root.
		sed -i -e "s:install --basedir=\$\$dir:install --basedir=\$\$dir --root=$ROOT:" Makefile
		make DESTDIR="$ROOT" INSTALL_PREFIX="$ROOT" INSTALLDIRS=vendor install
		find "$ROOT" -name '*.la' -delete
		find "$ROOT" -name perllocal.pod -delete
		find "$ROOT" -name .packlist -delete
		install -Dm644 "$PKGLUADIR/files/snmpd.service" "$ROOT/usr/lib/systemd/system/snmpd.service"
		install -Dm644 "$PKGLUADIR/files/snmptrapd.service" "$ROOT/usr/lib/systemd/system/snmptrapd.service"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(split.libs)
		files.remove(split.dev)
	else
		files.keep(split[sub])
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			export LD_LIBRARY_PATH="$SRC/snmplib/.libs:$SRC/agent/.libs:$SRC/agent/helpers/.libs"
			"$ROOT/usr/bin/snmpget" --version 2>&1 | grep -F "$VER"
			"$ROOT/usr/bin/snmptranslate" -M "$ROOT/usr/share/snmp/mibs" -On SNMPv2-MIB::sysDescr.0 | grep -qx '.1.3.6.1.2.1.1.1.0'
			test -f "$ROOT/usr/lib/systemd/system/snmpd.service"
			ls "$ROOT"/usr/lib/perl5/vendor_perl/SNMP.pm >/dev/null 2>&1 || find "$ROOT/usr/lib" -name SNMP.pm | grep -q .
			find "$ROOT/usr/lib" -path '*site-packages*' -name '*netsnmp*' | grep -q .
		]],
		libs = [[
			test -e "$ROOT/usr/lib/libnetsnmp.so.45"
			readelf -d "$ROOT/usr/lib/libnetsnmp.so.45" | grep -q 'libcrypto'
		]],
		dev = [[
			"$ROOT/usr/bin/net-snmp-config" --version | grep -F "$VER"
			test -f "$ROOT/usr/include/net-snmp/net-snmp-config.h"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
