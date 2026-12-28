local version = ZOI.VERSION or "3.12.1"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- Upstream's release tarballs; the hash is checked again as pinned.
-- Release signing key (Petr Lautrbach), as Fedora's package has it.
local signing_key = "68D21823342A13683AEB3E4EFB4C685B5DC1C13E"
local base = "https://github.com/SELinuxProject/selinux/releases/download/v" .. version .. "/"

-- The programs that keep a system running with SELinux, split as Fedora
-- splits them:
--   main:        restorecon, setfiles, fixfiles (file labels), semodule
--                (policy modules), setsebool, load_policy, sestatus, the
--                programs that make modules (semodule-utils), and the
--                service that labels every file at the start of the system
--                when /.autorelabel is there (files/, shorter than Fedora's)
--   python:      semanage (local changes to the policy), audit2allow,
--                audit2why, chcat and sepolicy
--   restorecond: a daemon that corrects the labels of files made in the
--                wrong place
-- newrole and run_init, for policies with several roles, are left out.

metadata({
	name = "policycoreutils",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Programs to manage SELinux on a system",
	website = "https://github.com/SELinuxProject/selinux/wiki",
	git = "https://github.com/SELinuxProject/selinux",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The SELinux project",
		website = "https://github.com/SELinuxProject/selinux",
	},
	sub_packages = { "main", "python", "restorecond" },
	main_subs = { "main" },
	sub_bins = {
		main = { "fixfiles", "genhomedircon", "load_policy", "restorecon", "restorecon_xattr", "secon", "semodule", "semodule_expand", "semodule_link", "semodule_package", "semodule_unpackage", "sestatus", "setfiles", "setsebool", "unsetfiles" },
		python = { "audit2allow", "audit2why", "chcat", "semanage", "sepolgen", "sepolgen-ifgen", "sepolgen-ifgen-attr-helper", "sepolicy" },
		restorecond = { "restorecond" },
	},
	sub_backup = {
		main = { "${usrroot}/etc/selinux/fixfiles_exclude_dirs", "${usrroot}/etc/sestatus.conf" },
		python = {},
		restorecond = { "${usrroot}/etc/selinux/restorecond.conf", "${usrroot}/etc/selinux/restorecond_user.conf" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "python", "cli", "security", "selinux" },
	sources = {
		{
			url = base .. "policycoreutils-" .. version .. ".tar.gz",
			sha512 = "a38718f3a3400c613e9f04a002a05c2134c506d2c7e03b8d0c50853bb5c3120755543ba8cfaa4aa6a7eda4668992b4e6a94d74ccecdea0cb89988f9c58aeb3ab",
			sig = ".asc",
			keys = { signing_key },
		},
		{
			url = base .. "semodule-utils-" .. version .. ".tar.gz",
			sha512 = "5f46f6cafc6831a3c47e9769da5b7a5ddc11f80dd0d85e44364779a1c7b93beace2ca21f34c561119713d3d6f18f3962aa8119044261f334311166376d9630f6",
			sig = ".asc",
			keys = { signing_key },
		},
		{
			url = base .. "selinux-python-" .. version .. ".tar.gz",
			sha512 = "0d4fad656a3ba521a100f46c88d25c83a64812fc3b6c5d206163cdc2b62fb120f754392014616991ef17879af153959eaa6d7e23aa3e11d001625b08dde1c360",
			sig = ".asc",
			keys = { signing_key },
		},
		{
			url = base .. "restorecond-" .. version .. ".tar.gz",
			sha512 = "3f19fce64d45a856f15d8bc511c209c2278a5fab3e53281f9adc7bcfc243bd2bfc6143a86b710c70dc8b7836ab033311cfe867236acec2467a7cc630ec3522ea",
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
					"zoi:@core/audit:dev",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2:devel",
					"zoi:@core/libselinux",
					"zoi:@core/libsemanage:dev",
					"zoi:@core/libsepol",
					"zoi:@core/libsepol:static",
					"zoi:@core/make",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/audit:python",
			"zoi:@core/checkpolicy",
			"zoi:@core/libselinux:python",
			"zoi:@core/libsemanage:python",
			"zoi:@core/python/setools",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/audit:libs",
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/diffutils",
					"zoi:@core/findutils",
					"zoi:@core/gawk",
					"zoi:@core/glibc",
					"zoi:@core/grep",
					"zoi:@core/libselinux",
					"zoi:@core/libsemanage",
					"zoi:@core/libsepol",
					"zoi:@core/sed",
					"zoi:@core/systemd",
					"zoi:@core/util-linux",
				},
			},
			python = {
				required = {
					"zoi:@core/audit:python",
					"zoi:@core/bash",
					"zoi:@core/checkpolicy",
					"zoi:@core/libselinux:python",
					"zoi:@core/libsemanage:python",
					"zoi:@core/policycoreutils",
					"zoi:@core/python",
					"zoi:@core/python/setools",
				},
			},
			restorecond = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libselinux",
					"zoi:@core/policycoreutils",
					"zoi:@core/systemd",
				},
			},
		},
	},
})

-- Upstream's Makefiles: one prefix, and no sbin.
local args = { "PREFIX=/usr", "LIBDIR=/usr/lib", "SHLIBDIR=/usr/lib", "SBINDIR=/usr/bin" }
table.insert(args, "LIBSEPOLA=/usr/lib/libsepol.a")
table.insert(args, "PYTHON=python3")
local python_src = "selinux-python-" .. version
-- Its Makefile asks pkg-config for systemd's unit directories, and systemd's
-- .pc file is not in the build: the units landed in the root.
local restorecond_args = {
	"SYSTEMDSYSTEMUNITDIR=/usr/lib/systemd/system",
	"SYSTEMDUSERUNITDIR=/usr/lib/systemd/user",
}
for _, arg in ipairs(args) do
	table.insert(restorecond_args, arg)
end
-- What selinux-python's top Makefile builds, without sepolicy (pip).
local python_args = { "SUBDIRS=audit2allow semanage sepolgen chcat po" }
for _, arg in ipairs(args) do
	table.insert(python_args, arg)
end

function prepare()
	once.run("prepared", function()
		-- For policies with several roles; newrole would be setuid root.
		sh.run([[sed -i -E '/^SUBDIRS/s/ (newrole|run_init)//g' "policycoreutils-$VER/Makefile"]], { VER = version })
	end)
end

function build()
	once.run("built", function()
		for _, dir in ipairs({ "policycoreutils-", "semodule-utils-", "restorecond-" }) do
			autotools.make(dir .. version, args)
		end
		autotools.make(python_src, python_args)
		python.build(python_src .. "/sepolicy")
	end)
end

function package(a)
	local sub = (a and a.sub) or "main"
	if sub == "main" then
		autotools.install("policycoreutils-" .. version, args)
		autotools.install("semodule-utils-" .. version, args)
		sh.run([[
			install -Dm755 "$PKGLUADIR/files/autorelabel" "$ROOT/usr/libexec/selinux/selinux-autorelabel"
			install -Dm755 "$PKGLUADIR/files/autorelabel-generator" \
				"$ROOT/usr/lib/systemd/system-generators/selinux-autorelabel-generator"
			install -Dm644 -t "$ROOT/usr/lib/systemd/system" \
				"$PKGLUADIR/files/selinux-autorelabel.service" "$PKGLUADIR/files/selinux-autorelabel.target"
			# Not /.snapshots: Zoi labels its records of the snapshots there with
			# setfiles, and leaves out what this lists. Each snapshot is a
			# filesystem of its own, which setfiles does not enter.
			install -Dm644 "$PKGLUADIR/files/fixfiles_exclude_dirs" "$ROOT/etc/selinux/fixfiles_exclude_dirs"
		]])
	elseif sub == "python" then
		autotools.install(python_src, python_args)
		python.install(python_src .. "/sepolicy")
		-- As upstream's install target.
		sh.run(
			[[
			cd "$SRC/sepolicy"
			install -Dm755 sepolicy.py "$ROOT/usr/bin/sepolicy"
			ln -s sepolicy "$ROOT/usr/bin/sepolgen"
			install -Dm644 -t "$ROOT/usr/share/man/man8" *.8
			install -Dm644 sepolicy-bash-completion.sh "$ROOT/usr/share/bash-completion/completions/sepolicy"
			# Its window needs system-config-selinux.
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			rm "$site"/sepolicy/gui.py "$site"/sepolicy/sepolicy.glade "$ROOT/usr/share/man/man8/sepolicy-gui.8"
		]],
			{ SRC = python_src }
		)
	else
		autotools.install("restorecond-" .. version, restorecond_args)
		sh.run([[
			rm -r "$ROOT/etc/rc.d"
			sed -i 's|/usr/sbin/|/usr/bin/|' "$ROOT"/usr/lib/systemd/{system,user}/*.service \
				"$ROOT"/usr/share/dbus-1/services/*.service "$ROOT"/etc/xdg/autostart/*.desktop
		]])
	end
	zlicense("policycoreutils-" .. version .. "/LICENSE")
end

function test(a)
	local sub = (a and a.sub) or "main"
	local checks = {
		main = [[
			w="$(mktemp -d)"
			# setfiles reads contexts, and says what is wrong with a bad one.
			printf '/etc(/.*)?\tsystem_u:object_r:etc_t:s0\n' > "$w/good"
			printf '/etc(/.*\tsystem_u:object_r:etc_t:s0\n' > "$w/bad"
			mkdir -p "$w/root/etc"
			"$ROOT/usr/bin/setfiles" -n -r "$w/root" "$w/good" "$w/root"
			! "$ROOT/usr/bin/setfiles" -n -r "$w/root" "$w/bad" "$w/root"
			# A module goes from source to package.
			printf 'module zoi 1.0;\nrequire { type etc_t; class file read; }\ntype zoi_t;\nallow zoi_t etc_t:file read;\n' > "$w/zoi.te"
			checkmodule -M -m -o "$w/zoi.mod" "$w/zoi.te"
			"$ROOT/usr/bin/semodule_package" -o "$w/zoi.pp" -m "$w/zoi.mod"
			"$ROOT/usr/libexec/selinux/hll/pp" "$w/zoi.pp" | grep -F '(allow zoi_t etc_t (file (read)))'
			rm -r "$w"
			bash -n "$ROOT/usr/libexec/selinux/selinux-autorelabel"
			bash -n "$ROOT/usr/lib/systemd/system-generators/selinux-autorelabel-generator"
			test ! -e "$ROOT/usr/bin/newrole"
			# Zoi could not label its records of the snapshots with it.
			if grep -x '/\.snapshots/*' "$ROOT/etc/selinux/fixfiles_exclude_dirs"; then exit 1; fi
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			export PYTHONPATH="$site"
			python3 -c 'import seobject, sepolgen, sepolicy'
			# Their first line has python3 -EsI, which ignores PYTHONPATH.
			python3 "$ROOT/usr/bin/semanage" --help | grep fcontext
			# audit2allow needs a policy, and a build root has none loaded.
			w="$(mktemp -d)"
			printf '%s\n' 'class file' 'sid kernel' 'class file { read }' \
				'type etc_t;' 'type zoi_t;' 'role system_r;' 'role system_r types zoi_t;' \
				'allow zoi_t zoi_t:file read;' 'user system_u roles system_r;' \
				'sid kernel system_u:system_r:zoi_t' > "$w/policy.conf"
			checkpolicy -o "$w/policy" "$w/policy.conf"
			printf 'type=AVC msg=audit(1.1:1): avc:  denied  { read } for  pid=1 comm="x" name="y" scontext=system_u:system_r:zoi_t tcontext=system_u:object_r:etc_t tclass=file permissive=0\n' |
				python3 "$ROOT/usr/bin/audit2allow" -p "$w/policy" | grep -F 'allow zoi_t etc_t:file read;'
			rm -r "$w"
		]],
		restorecond = [[
			test -x "$ROOT/usr/bin/restorecond"
			grep -Fx 'ExecStart=/usr/bin/restorecond -F' "$ROOT/usr/lib/systemd/system/restorecond.service"
			grep -Fx 'ExecStart=/usr/bin/restorecond -u' "$ROOT/usr/lib/systemd/user/restorecond_user.service"
			grep -Fx 'Exec=/usr/bin/restorecond -u' "$ROOT/usr/share/dbus-1/services/org.selinux.Restorecond.service"
			grep -Fx 'Exec=/usr/bin/restorecond -u' "$ROOT/etc/xdg/autostart/restorecond.desktop"
			test -f "$ROOT/etc/selinux/restorecond.conf"
			test -f "$ROOT/etc/selinux/restorecond_user.conf"
			! grep -r /usr/sbin "$ROOT/usr/lib/systemd" "$ROOT/usr/share/dbus-1" "$ROOT/etc"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
