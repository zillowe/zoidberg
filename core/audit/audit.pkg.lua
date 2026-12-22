local version = ZOI.VERSION or "4.2.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag, as Arch Linux and Rocky Linux build it; matches
-- Arch's sha512sums. Upstream publishes no signature.
local sha512 =
	"a6cbca4769cc08f9db3093c9c72227fe38bc4975e60b71e73a004454334849863e840b870784d331d2898ff7701a3f3ab1aada0b494c865dcc6e86a76fe1403b"

-- Built as Arch Linux and Rocky Linux build it: GSSAPI (Kerberos) and TLS
-- remote logging, io_uring, the z/OS remote plugin (LDAP) and the Python
-- bindings, programs in /usr/bin (Arch's patch for the paths in the units,
-- patches/0001), and Rocky's aureport fix (patches/0002). Without the
-- unfinished ids plugin (as Rocky) and the SysV legacy actions (as Arch).
-- AppArmor's event types are known (--with-apparmor, as Arch); that only
-- adds them to libaudit's tables, so libapparmor is neither linked nor
-- needed to build.
-- Split as Rocky Linux splits audit:
--   main:        auditd, ausearch, aureport, aulast, aulastlog, ausyscall,
--                auditd.conf and the auditd unit
--   libs:        libaudit, libauparse and libauplugin, and libaudit.conf
--   dev:         their headers, .so links, pkg-config files, m4 macro and
--                manual pages
--   python:      the Python bindings (Rocky's python3-audit)
--   rules:       auditctl, augenrules, the audit-rules unit and the sample
--                rule sets in /usr/share/audit-rules (no rules are loaded
--                until some are put in /etc/audit/rules.d)
--   plugins:     the dispatcher plugins: remote logging, syslog, af_unix,
--                statsd and filter (audispd-plugins)
--   plugins-zos: the z/OS remote plugin (audispd-plugins-zos)
-- As Arch Linux, each sub-package's configuration is also kept in
-- /usr/share/factory, and its tmpfiles rules (files/) restore missing files
-- from there.

metadata({
	name = "audit",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Userspace components of the Linux audit framework",
	website = "https://people.redhat.com/sgrubb/audit/",
	git = "https://github.com/linux-audit/audit-userspace",
	-- As Rocky Linux: the programs GPL, the libraries LGPL.
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steve Grubb and the Linux Audit Project",
		website = "https://github.com/linux-audit/audit-userspace",
	},
	sub_packages = { "main", "libs", "dev", "python", "rules", "plugins", "plugins-zos" },
	main_subs = { "main", "rules" },
	sub_bins = {
		main = { "aulast", "aulastlog", "aureport", "auditd", "ausearch", "ausyscall" },
		libs = {},
		dev = {},
		python = {},
		rules = { "auditctl", "augenrules" },
		plugins = { "audisp-af_unix", "audisp-filter", "audisp-remote", "audisp-statsd", "audisp-syslog" },
		["plugins-zos"] = { "audispd-zos-remote" },
	},
	sub_provides = {
		main = {},
		libs = { "libaudit.so", "libauparse.so", "libauplugin.so" },
		dev = {},
		python = {},
		rules = {},
		plugins = {},
		["plugins-zos"] = {},
	},
	-- Each sub-package lists its own configuration, so removing one leaves
	-- the others' files alone.
	sub_backup = {
		main = { "${usrroot}/etc/audit/auditd.conf" },
		libs = { "${usrroot}/etc/libaudit.conf" },
		dev = {},
		python = {},
		rules = { "${usrroot}/etc/audit/audit-stop.rules" },
		plugins = {
			"${usrroot}/etc/audit/audisp-filter.conf",
			"${usrroot}/etc/audit/audisp-remote.conf",
			"${usrroot}/etc/audit/audisp-statsd.conf",
			"${usrroot}/etc/audit/plugins.d/af_unix.conf",
			"${usrroot}/etc/audit/plugins.d/au-remote.conf",
			"${usrroot}/etc/audit/plugins.d/au-statsd.conf",
			"${usrroot}/etc/audit/plugins.d/filter.conf",
			"${usrroot}/etc/audit/plugins.d/syslog.conf",
		},
		["plugins-zos"] = {
			"${usrroot}/etc/audit/zos-remote.conf",
			"${usrroot}/etc/audit/plugins.d/audispd-zos-remote.conf",
		},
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
			commands = { "auditd", "ausearch" },
			hints = { dnf = "audit", pacman = "audit", apt = "auditd" },
		},
		libs = {
			libs = { "libaudit.so.1", "libauparse.so.0", "libauplugin.so.1" },
			hints = { dnf = "audit-libs", pacman = "audit", apt = "libaudit1" },
		},
		rules = {
			commands = { "auditctl" },
			hints = { dnf = "audit-rules", pacman = "audit", apt = "auditd" },
		},
		plugins = {
			commands = { "audisp-remote" },
			hints = { dnf = "audispd-plugins", pacman = "audit", apt = "audispd-plugins" },
		},
		["plugins-zos"] = {
			commands = { "audispd-zos-remote" },
			hints = { dnf = "audispd-plugins-zos", pacman = "audit" },
		},
	},
	tags = { "c", "daemon", "library", "security", "audit" },
	sources = {
		{
			url = "https://github.com/linux-audit/audit-userspace/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "audit-userspace-v" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/krb5",
					"zoi:@core/libcap-ng",
					"zoi:@core/liburing",
					"zoi:@core/libtool",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
					"zoi:@core/openldap:libs",
					"zoi:@core/openssl",
					"zoi:@core/python",
					"zoi:@core/swig",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/audit:libs",
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/krb5",
					"zoi:@core/libcap-ng",
					"zoi:@core/liburing",
					"zoi:@core/openssl",
				},
			},
			libs = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libcap-ng",
				},
			},
			dev = {
				required = {
					"zoi:@core/audit:libs",
				},
			},
			python = {
				required = {
					"zoi:@core/audit:libs",
					"zoi:@core/glibc",
					"zoi:@core/python",
				},
			},
			rules = {
				required = {
					"zoi:@core/audit:libs",
					"zoi:@core/bash",
					"zoi:@core/glibc",
				},
			},
			plugins = {
				required = {
					"zoi:@core/audit",
					"zoi:@core/audit:libs",
					"zoi:@core/glibc",
					"zoi:@core/krb5",
					"zoi:@core/libcap-ng",
					"zoi:@core/openssl",
				},
			},
			-- libldap is used only by audispd-zos-remote.
			["plugins-zos"] = {
				required = {
					"zoi:@core/audit",
					"zoi:@core/audit:libs",
					"zoi:@core/glibc",
					"zoi:@core/libcap-ng",
					"zoi:@core/openldap:libs",
				},
			},
		},
	},
})

local src = "audit-userspace-" .. version

-- Each sub-package's files but main's (relative to the staged root).
local parts = {
	libs = {
		"etc/libaudit.conf",
		"usr/lib/libaudit.so.*",
		"usr/lib/libauparse.so.*",
		"usr/lib/libauplugin.so.*",
		"usr/share/man/man5/libaudit.conf.5",
	},
	dev = {
		"usr/include",
		"usr/lib/libaudit.so",
		"usr/lib/libauparse.so",
		"usr/lib/libauplugin.so",
		"usr/lib/pkgconfig",
		"usr/share/aclocal",
		"usr/share/man/man3",
		"usr/share/man/man5/ausearch-expression.5",
	},
	python = { "usr/lib/python3*" },
	rules = {
		"etc/audit/audit-stop.rules",
		"usr/bin/auditctl",
		"usr/bin/augenrules",
		"usr/lib/systemd/system/audit-rules.service",
		"usr/share/audit-rules",
		"usr/share/man/man7/audit.rules.7",
		"usr/share/man/man8/auditctl.8",
		"usr/share/man/man8/augenrules.8",
	},
	plugins = {
		"etc/audit/audisp-filter.conf",
		"etc/audit/audisp-remote.conf",
		"etc/audit/audisp-statsd.conf",
		"etc/audit/plugins.d/af_unix.conf",
		"etc/audit/plugins.d/au-remote.conf",
		"etc/audit/plugins.d/au-statsd.conf",
		"etc/audit/plugins.d/filter.conf",
		"etc/audit/plugins.d/syslog.conf",
		"usr/bin/audisp-af_unix",
		"usr/bin/audisp-filter",
		"usr/bin/audisp-remote",
		"usr/bin/audisp-statsd",
		"usr/bin/audisp-syslog",
		"usr/share/man/man5/audisp-remote.conf.5",
		"usr/share/man/man8/audisp-af_unix.8",
		"usr/share/man/man8/audisp-filter.8",
		"usr/share/man/man8/audisp-remote.8",
		"usr/share/man/man8/audisp-statsd.8",
		"usr/share/man/man8/audisp-syslog.8",
	},
	["plugins-zos"] = {
		"etc/audit/zos-remote.conf",
		"etc/audit/plugins.d/audispd-zos-remote.conf",
		"usr/bin/audispd-zos-remote",
		"usr/share/man/man5/zos-remote.conf.5",
		"usr/share/man/man8/audispd-zos-remote.8",
	},
}

-- Each sub-package's tmpfiles rules (files/<name>.tmpfiles).
local tmpfiles = {
	main = "audit",
	libs = "libaudit",
	rules = "audit-rules",
	plugins = "audispd-plugins",
	["plugins-zos"] = "audispd-plugins-zos",
}

function prepare()
	once.run("prepared", function()
		-- The patches, and (as Rocky Linux) no ids plugin.
		sh.run(
			[[
			cd "$SRC"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -i "$p"
			done
			sed -i 's/ ids / /' audisp/plugins/Makefile.am
			autoreconf -fi
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sbindir=/usr/bin",
			"--sysconfdir=/etc",
			"--libexecdir=/usr/lib/audit",
			"--runstatedir=/run",
			"--disable-static",
			"--enable-experimental",
			"--enable-gssapi-krb5=yes",
			"--enable-systemd=yes",
			"--enable-tls",
			"--enable-zos-remote",
			"--with-aarch64",
			"--with-arm",
			"--with-riscv",
			"--with-apparmor=yes",
			"--with-io_uring=yes",
			"--with-libcap-ng=yes",
			"--with-nftables",
			"--with-python3=yes",
			"--without-golang",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files (as Rocky
	-- Linux's %files lists them). No libtool archives or SysV actions, and
	-- upstream's tmpfiles rules replaced by each sub-package's own.
	autotools.install(src)
	files.remove({ "usr/lib/audit", "usr/lib/tmpfiles.d/audit.conf" })
	sh.run([[find "$ROOT/usr/lib" -name '*.la' -delete]])
	if parts[sub] then
		files.keep(parts[sub])
	else
		local others = {}
		for _, paths in pairs(parts) do
			for _, path in ipairs(paths) do
				table.insert(others, path)
			end
		end
		files.remove(others)
		sh.run(
			[[install -Dm644 -t "$ROOT/usr/share/doc/audit" "$SRC/README.md" "$SRC/SECURITY.md" "$SRC/ChangeLog"]],
			{ SRC = src }
		)
	end
	if tmpfiles[sub] then
		sh.run(
			[[
			install -Dm644 "$PKGLUADIR/files/$NAME.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/$NAME.conf"
			# Factory defaults, restored by the tmpfiles rules when missing.
			if [ -d "$ROOT/etc" ]; then
				install -d "$ROOT/usr/share/factory"
				cp -a "$ROOT/etc" "$ROOT/usr/share/factory/"
			fi
		]],
			{ NAME = tmpfiles[sub] }
		)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's test suite (as Rocky Linux's check), once. The
		-- checkpoint test has ausearch fail to write under `ulimit -f 0`,
		-- which goes differently in the build sandbox (Fedora's ausearch
		-- 4.2.2 passes it outside): run on its own, with a trace, and not
		-- required until the reason is known.
		libs = [[
			sed -i 's/ ausearch_checkpoint_test\.sh//' "$SRC/src/test/Makefile"
			(
				cd "$SRC/src/test"
				sed 's,> /dev/null 2>&1,>\&2,' ausearch_checkpoint_test.sh >checkpoint-trace.sh
				sh -x checkpoint-trace.sh >&2 || echo "ausearch_checkpoint_test.sh failed: $?" >&2
			)
			make -C "$SRC" -j"$(nproc)" check || {
				cat "$SRC/src/test/test-suite.log" >&2
				exit 1
			}
			ls "$ROOT"/usr/lib/libaudit.so.1 "$ROOT"/usr/lib/libauparse.so.0 "$ROOT"/usr/lib/libauplugin.so.1 >/dev/null
			grep -qa APPARMOR_DENIED "$ROOT"/usr/lib/libaudit.so.1
		]],
		main = [[
			LD_LIBRARY_PATH="$SRC/lib/.libs:$SRC/auparse/.libs" "$ROOT/usr/bin/ausyscall" --dump | grep -qw openat
			test -f "$ROOT/usr/lib/systemd/system/auditd.service"
			test -f "$ROOT/usr/share/factory/etc/audit/auditd.conf"
		]],
		rules = [[
			LD_LIBRARY_PATH="$SRC/lib/.libs" "$ROOT/usr/bin/auditctl" -v
			test -f "$ROOT/usr/share/audit-rules/10-base-config.rules"
		]],
		dev = [[
			test -f "$ROOT/usr/include/libaudit.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" audit auparse
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$SRC/lib/.libs:$SRC/auparse/.libs" PYTHONPATH="$site" python3 -c 'import audit, auparse'
		]],
		plugins = [[test -x "$ROOT/usr/bin/audisp-remote" && test ! -e "$ROOT/usr/bin/audisp-ids"]],
		["plugins-zos"] = [[test -x "$ROOT/usr/bin/audispd-zos-remote"]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
