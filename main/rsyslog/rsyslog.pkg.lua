local version = ZOI.VERSION or "8.2612.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, unsigned. The sha512 matches Fedora's sources,
-- the sha256 is the one published with the release.
local sha512 =
	"c76899dec03ab0bbfbc0fdbb04f8a77d0c5571e1ce4f9fdc529fa8cab4bef2ad9639cce9275fde8e89e946c0ab148d9a936007761c23cd646dee2311b29f96f0"
local sha256 = "b9e5b35504236d9ae810727918f158018a11c305caa7b390b402fd7aff64a25e"

-- rsyslog, a system log daemon: for log files in the traditional places, and
-- for sending logs to another computer or a database. The systemd journal
-- works without it.
--
-- Upstream releases every two months and fixes security problems in daily
-- snapshots in between; patches/ has those fixes for this release. An
-- update can drop the ones it includes, and should look for new ones:
-- https://github.com/rsyslog/rsyslog/security/advisories
--
-- Modules as Fedora has them, those with libraries of their own apart:
--   main:      the daemon, with TLS (OpenSSL)
--   gnutls:    TLS with GnuTLS
--   gssapi:    Kerberos
--   http:      sending to HTTP servers and Elasticsearch, reading Docker's logs
--   mysql, pgsql: writing to databases
--   normalize: turning messages into fields (liblognorm)
--   relp:      RELP, which loses no messages
--   snmp:      SNMP traps
-- Left out: modules that need libraries Zoidberg does not have, and those
-- for cloud services.
--
-- rsyslog.service, off until enabled, is a tightened version of Fedora's,
-- with a configuration of our own (files/): it copies the journal to
-- /var/log/messages, secure, maillog and cron, which only root can read.
-- Unlike Fedora's, it does not write emergencies to every terminal, as
-- journald already does.

metadata({
	name = "rsyslog",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "System log daemon with filters, databases and forwarding",
	website = "https://www.rsyslog.com/",
	git = "https://github.com/rsyslog/rsyslog",
	license = "Apache-2.0 AND BSD-3-Clause AND GPL-3.0-or-later AND LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rainer Gerhards, Adiscon GmbH",
		website = "https://www.rsyslog.com/",
	},
	sub_packages = { "main", "gnutls", "gssapi", "http", "mysql", "normalize", "pgsql", "relp", "snmp" },
	main_subs = { "main" },
	sub_bins = {
		main = { "rscryutil", "rsyslogd" },
		gnutls = {},
		gssapi = {},
		http = {},
		mysql = {},
		normalize = {},
		pgsql = {},
		relp = {},
		snmp = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/logrotate.d/rsyslog",
			"${usrroot}/etc/rsyslog.conf",
		},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			commands = { "rsyslogd" },
			hints = { dnf = "rsyslog", apt = "rsyslog" },
		},
	},
	tags = { "c", "daemon", "logging", "networking" },
	sources = {
		{
			url = "https://github.com/rsyslog/rsyslog/releases/download/v"
				.. version
				.. "/rsyslog-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/gnutls",
					"zoi:@core/krb5",
					"zoi:@core/libcap-ng",
					"zoi:@core/libyaml",
					"zoi:@core/linux/api-headers",
					"zoi:@core/make",
					"zoi:@core/mariadb-connector-c",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/postgresql:libs",
					"zoi:@core/systemd",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/libestr",
					"zoi:@main/libfastjson",
					"zoi:@main/liblognorm",
					"zoi:@main/librelp",
					"zoi:@main/net-snmp:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libcap-ng",
					"zoi:@core/libyaml",
					"zoi:@core/openssl",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
					"zoi:@main/libestr",
					"zoi:@main/libfastjson",
				},
				optional = {
					"zoi:@core/logrotate: keeps the logs small",
					"zoi:@main/rsyslog:gnutls: TLS with GnuTLS",
					"zoi:@main/rsyslog:gssapi: Kerberos",
					"zoi:@main/rsyslog:http: HTTP, Elasticsearch and Docker",
					"zoi:@main/rsyslog:mysql: writing to MariaDB",
					"zoi:@main/rsyslog:normalize: turning messages into fields",
					"zoi:@main/rsyslog:pgsql: writing to PostgreSQL",
					"zoi:@main/rsyslog:relp: the RELP protocol",
					"zoi:@main/rsyslog:snmp: SNMP traps",
				},
			},
			gnutls = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@main/rsyslog",
				},
			},
			gssapi = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/krb5",
					"zoi:@main/rsyslog",
				},
			},
			http = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/glibc",
					"zoi:@core/zlib",
					"zoi:@main/libestr",
					"zoi:@main/libfastjson",
					"zoi:@main/rsyslog",
				},
			},
			mysql = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/mariadb-connector-c",
					"zoi:@main/rsyslog",
				},
			},
			normalize = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/libestr",
					"zoi:@main/libfastjson",
					"zoi:@main/liblognorm",
					"zoi:@main/rsyslog",
				},
			},
			pgsql = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/postgresql:libs",
					"zoi:@main/rsyslog",
				},
			},
			relp = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/librelp",
					"zoi:@main/rsyslog",
				},
			},
			snmp = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/net-snmp:libs",
					"zoi:@main/rsyslog",
				},
			},
		},
	},
})

service({
	units = {
		systemd = { "rsyslog.service" },
	},
})

local src = "rsyslog-" .. version
local dir = "usr/lib/rsyslog/"
-- The modules of each sub-package; main has all others.
local modules = {
	gnutls = { "lmnsd_gtls.so" },
	gssapi = { "imgssapi.so", "lmgssutil.so", "lmnsd_gssapi.so", "omgssapi.so" },
	http = { "fmhttp.so", "imdocker.so", "omelasticsearch.so", "omhttp.so" },
	mysql = { "ommysql.so" },
	normalize = { "mmnormalize.so", "pmnormalize.so" },
	pgsql = { "ompgsql.so" },
	relp = { "imrelp.so", "omrelp.so" },
	snmp = { "mmsnmptrapd.so", "omsnmp.so" },
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--disable-testbench",
			"--disable-libgcrypt",
			"--disable-omkinesis",
			"--enable-elasticsearch",
			"--enable-gnutls",
			"--enable-gssapi-krb5",
			"--enable-imdocker",
			"--enable-imfile",
			"--enable-imjournal",
			"--enable-improg",
			"--enable-impstats",
			"--disable-impstats-push",
			"--enable-imptcp",
			"--enable-libcap-ng",
			"--enable-libsystemd",
			"--enable-libzstd",
			"--enable-mail",
			"--enable-mmanon",
			"--enable-mmaudit",
			"--enable-mmcount",
			"--enable-mmfields",
			"--enable-mmjsonparse",
			"--enable-mmnormalize",
			"--enable-mmpstrucdata",
			"--enable-mmrm1stspace",
			"--enable-mmsequence",
			"--enable-mmsnmptrapd",
			"--enable-mmtaghostname",
			"--enable-mmutf8fix",
			"--enable-mysql",
			"--enable-omhttp",
			"--enable-omjournal",
			"--enable-omprog",
			"--enable-omstdout",
			"--enable-omuxsock",
			"--enable-openssl",
			"--enable-openssl_crypto_provider",
			"--enable-pgsql",
			"--enable-pmaixforwardedfrom",
			"--enable-pmcisconames",
			"--enable-pmlastmsg",
			"--enable-pmnormalize",
			"--enable-pmsnare",
			"--enable-relp",
			"--enable-snmp",
			"--enable-unlimited-select",
			"--enable-usertools",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib/rsyslog" -name '*.la' -delete]])
	local own = modules[sub]
	if own then
		local paths = {}
		for _, name in ipairs(own) do
			table.insert(paths, dir .. name)
		end
		files.keep(paths)
	else
		for _, names in pairs(modules) do
			for _, name in ipairs(names) do
				files.remove({ dir .. name })
			end
		end
		sh.run([[
			f="$PKGLUADIR/files"
			install -Dm644 "$f/rsyslog.conf" "$ROOT/etc/rsyslog.conf"
			install -d "$ROOT/etc/rsyslog.d"
			install -Dm644 "$f/rsyslog.logrotate" "$ROOT/etc/logrotate.d/rsyslog"
			install -Dm644 "$f/rsyslog.service" "$ROOT/usr/lib/systemd/system/rsyslog.service"
		]])
	end
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.ASL20")
	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if modules[sub] then
		-- Each module is there and has the entry point rsyslogd calls.
		for _, name in ipairs(modules[sub]) do
			sh.run([[
				m="$ROOT/usr/lib/rsyslog/$NAME"
				readelf -d "$m" > /dev/null
				readelf -sW --dyn-syms "$m" | grep -qw modInit
			]], { NAME = name })
		end
		return true
	end
	-- Upstream's testbench is thousands of scripts for hours, with ports of
	-- their own. The staged daemon accepts the installed configuration, and
	-- writes a message that comes over TCP on localhost to a file.
	sh.run([[
		b="$ROOT/usr/bin/rsyslogd"
		m="$ROOT/usr/lib/rsyslog"
		"$b" -v | grep -qF "$VER"
		d="$(mktemp -d /tmp/rsyslog-test.XXXXXX)"
		sed "s|/var/lib/rsyslog|$d|" "$ROOT/etc/rsyslog.conf" > "$d/installed.conf"
		"$b" -N1 -M "$m" -f "$d/installed.conf"
		cat > "$d/test.conf" <<C
global(workDirectory="$d")
module(load="imptcp")
input(type="imptcp" address="127.0.0.1" port="18514")
action(type="omfile" file="$d/out")
C
		"$b" -n -M "$m" -f "$d/test.conf" -i "$d/pid" > "$d/log" 2>&1 &
		pid=$!
		ok=
		for i in $(seq 30); do
			if (exec 3<>/dev/tcp/127.0.0.1/18514 && printf '<13>Jan  1 00:00:00 host zoi: needle\n' >&3) 2>/dev/null; then
				sleep 1
				if grep -qs 'zoi: needle' "$d/out"; then ok=1; break; fi
			fi
			sleep 1
		done
		kill "$pid"
		wait "$pid" || true
		test "$ok" = 1 || { cat "$d/log"; exit 1; }
		rm -rf "$d"
	]], { VER = version })
	return true
end
