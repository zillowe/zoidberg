local version = ZOI.VERSION or "4.2.2"
local sha512 =
	"a6cbca4769cc08f9db3093c9c72227fe38bc4975e60b71e73a004454334849863e840b870784d331d2898ff7701a3f3ab1aada0b494c865dcc6e86a76fe1403b"

metadata({
	name = "audit",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Userspace components of the audit framework",
	website = "https://github.com/linux-audit/audit-userspace",
	license = "GPL-2.0-or-later AND LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Linux Audit Project",
		website = "https://github.com/linux-audit/audit-userspace",
	},
	bins = {
		"aulast",
		"aulastlog",
		"aureport",
		"ausearch",
		"ausyscall",
		"auditctl",
		"auditd",
		"augenrules",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		python = {},
		plugins = {
			"audisp-af_unix",
			"audisp-filter",
			"audisp-ids",
			"audisp-remote",
			"audisp-statsd",
			"audisp-syslog",
		},
		["plugins-zos"] = { "audispd-zos-remote" },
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
			libs = { "libaudit.so.1", "libauparse.so.0", "libauplugin.so.1" },
			hints = { dnf = "audit-libs", pacman = "audit" },
		},
		plugins = {
			commands = { "audisp-filter" },
			hints = { dnf = "audispd-plugins" },
		},
		["plugins-zos"] = {
			commands = { "audispd-zos-remote" },
			hints = { dnf = "audispd-plugins-zos" },
		},
	},
	-- plugins / plugins-zos: the audit event dispatcher plugins and their
	-- configs, Arch's audispd-plugins and audispd-plugins-zos.
	sub_packages = { "main", "python", "plugins", "plugins-zos" },
	main_subs = { "main" },
	-- main's configuration; each other sub-package lists its own, so
	-- removing one leaves the others' files alone.
	backup = {
		"${usrroot}/etc/libaudit.conf",
		"${usrroot}/etc/audit/audit-stop.rules",
		"${usrroot}/etc/audit/auditd.conf",
	},
	sub_backup = {
		python = {},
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
	tags = { "c", "daemon", "library", "security", "audit" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/krb5",
					"zoi:@core/libcap-ng",
					"zoi:@core/openldap:libs",
					"zoi:@core/libtool",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/python",
					"zoi:@core/swig",
					"zoi:@core/systemd",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			-- libldap is only used by audispd-zos-remote, now in plugins-zos
			-- (as Arch).
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/krb5",
					"zoi:@core/libcap-ng",
				},
			},
			plugins = {
				required = {
					"zoi:@core/audit",
					"zoi:@core/glibc",
					"zoi:@core/krb5",
					"zoi:@core/libcap-ng",
				},
			},
			["plugins-zos"] = {
				required = {
					"zoi:@core/audit",
					"zoi:@core/glibc",
					"zoi:@core/libcap-ng",
					"zoi:@core/openldap:libs",
				},
			},
			python = {
				required = {
					"zoi:@core/audit",
					"zoi:@core/glibc",
					"zoi:@core/python",
				},
			},
		},
	},
})

local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

-- Files Arch moves out of audit into audispd-plugins and audispd-plugins-zos
-- (relative to the install root).
local plugin_files = {
	plugins = {
		"etc/audit/audisp-filter.conf",
		"etc/audit/audisp-remote.conf",
		"etc/audit/audisp-statsd.conf",
		"etc/audit/ids.conf",
		"etc/audit/plugins.d/af_unix.conf",
		"etc/audit/plugins.d/au-remote.conf",
		"etc/audit/plugins.d/au-statsd.conf",
		"etc/audit/plugins.d/audisp-ids.conf",
		"etc/audit/plugins.d/filter.conf",
		"etc/audit/plugins.d/syslog.conf",
		"usr/bin/audisp-af_unix",
		"usr/bin/audisp-filter",
		"usr/bin/audisp-ids",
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

function prepare()
	-- prepare() runs again for every sub-package in the same build
	-- directory; download, unpack and patch only once.
	if UTILS.FS.exists(BUILD_DIR .. "/audit-userspace-" .. version .. "/.zoi-prepared") then
		return
	end
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/linux-audit/audit-userspace/archive/refs/tags/v$VER.tar.gz" \
			-o "audit-userspace-v$VER.tar.gz"
		echo "$SHA512  audit-userspace-v$VER.tar.gz" | sha512sum -c -
		tar -xf "audit-userspace-v$VER.tar.gz"
		cd "audit-userspace-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/audit-4.1.2-executable_paths.patch"
		autoreconf -fiv
		touch .zoi-prepared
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
	-- As in Arch: GSSAPI (krb5) remote logging, the z/OS remote plugin
	-- (libldap) and the python bindings are enabled. Parlex ships no apparmor
	-- or liburing, so those stay disabled instead of linking build host
	-- copies.
	cmd(
		[[
		cd "audit-userspace-$VER"
		./configure \
			--enable-experimental \
			--enable-gssapi-krb5=yes \
			--enable-systemd=yes \
			--enable-zos-remote \
			--libexecdir=/usr/lib/audit \
			--prefix=/usr \
			--runstatedir=/run \
			--sbindir=/usr/bin \
			--sysconfdir=/etc \
			--with-aarch64 \
			--with-apparmor=no \
			--with-arm \
			--with-io_uring=no \
			--with-libcap-ng=yes \
			--with-nftables \
			--with-python3=yes
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
		touch "$BUILD_DIR/.zoi-built"
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local src = "audit-userspace-" .. version

	if sub == "main" or sub == "" then
		local moved = table.concat(plugin_files.plugins, " ") .. " " .. table.concat(plugin_files["plugins-zos"], " ")
		cmd(
			[[
			mkdir -p "$ROOT"
			make -C "audit-userspace-$VER" DESTDIR="$ROOT" install

			install -vDm644 "$PKGLUADIR/files/audit.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/audit.conf"
			rm -rf "$ROOT/usr/lib/audit"

			# The python bindings go to the python sub-package
			rm -rf "$ROOT"/usr/lib/python*

			# The dispatcher plugins go to the plugins and plugins-zos
			# sub-packages
			cd "$ROOT"
			for f in $MOVED; do
				rm -v "$f"
				rmdir -p --ignore-fail-on-non-empty "$(dirname "$f")"
			done
			cd - >/dev/null

			# Factory defaults, restored by the tmpfiles rules when missing
			install -vdm755 "$ROOT/usr/share/factory/"
			cp -av "$ROOT/etc" "$ROOT/usr/share/factory/"
		]],
			{ check = true, env = { VER = version, MOVED = moved } }
		)
		zdoc(src .. "/README.md")
		zdoc(src .. "/SECURITY.md")
		zdoc(src .. "/ChangeLog")
	elseif sub == "python" then
		cmd(
			[[
			# Install into a scratch root and keep only the python bindings, so
			# this does not depend on the main sub-package having been built.
			TMP_DIR="$(mktemp -d)"
			make -C "audit-userspace-$VER" DESTDIR="$TMP_DIR" install
			mkdir -p "$ROOT/usr/lib"
			cp -a "$TMP_DIR"/usr/lib/python* "$ROOT/usr/lib/"
			rm -rf "$TMP_DIR"
		]],
			opts
		)
	elseif plugin_files[sub] then
		cmd(
			[[
			# Install into a scratch root and keep only this sub-package's
			# files (moved out of main as Arch's _pick does).
			TMP_DIR="$(mktemp -d)"
			make -C "audit-userspace-$VER" DESTDIR="$TMP_DIR" install
			for f in $FILES; do
				install -d "$ROOT/$(dirname "$f")"
				cp -a "$TMP_DIR/$f" "$ROOT/$f"
			done
			rm -rf "$TMP_DIR"

			install -vDm644 "$PKGLUADIR/files/audispd-$SUB.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/audispd-$SUB.conf"

			# Factory defaults, restored by the tmpfiles rules when missing
			install -vdm755 "$ROOT/usr/share/factory/"
			cp -av "$ROOT/etc" "$ROOT/usr/share/factory/"
		]],
			{ check = true, env = { VER = version, SUB = sub, FILES = table.concat(plugin_files[sub], " ") } }
		)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
end

-- Runs the staged tools (auditctl -v only prints the version).
function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "plugins" then
		cmd([[test -x "$ROOT/usr/bin/audisp-remote"]], opts)
	elseif sub == "plugins-zos" then
		cmd([[test -x "$ROOT/usr/bin/audispd-zos-remote"]], opts)
	elseif sub == "python" then
		cmd([[find "$ROOT"/usr/lib/python* -path "*site-packages/*audit*" | grep -q .]], opts)
	else
		cmd([[LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/auditctl" -v]], opts)
	end
	return true
end
