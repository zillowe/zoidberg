local version = ZOI.VERSION or "45.34"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The commit Fedora's selinux-policy of this version is built from, and the
-- container-selinux release for it. The hashes match Fedora's sources files
-- (sha512); upstream signs neither.
local commit = "0bc1f569f730774761087e08377b1a6cc29f33a4"
local container = "2.251.0"

-- Fedora's SELinux policy, targeted: services run confined to what they
-- need, users and their programs do not. Built as Fedora builds it, with the
-- policy for containers (container-selinux) in it, and with labels for the
-- places Parlex Linux has programs in and Fedora does not
-- (files/parlex-contexts.py and files/parlex.fc).
--   main:  the policy, its modules (which semodule and semanage add local
--          changes to) and /etc/selinux/config
--   dev: the interfaces and Makefile to build modules with
-- SELinux is only on when the kernel starts with it, which is up to Zoi
-- (security() in system.lua).

metadata({
	name = "selinux-policy",
	repo = "core",
	version = version,
	revision = "8",
	description = "SELinux policy (targeted)",
	website = "https://github.com/fedora-selinux/selinux-policy",
	git = "https://github.com/fedora-selinux/selinux-policy",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Fedora SELinux team and the reference policy's authors",
		website = "https://github.com/fedora-selinux/selinux-policy",
	},
	sub_packages = { "main", "dev" },
	-- dev was called devel before.
	sub_replaces = {
		dev = { "@core/selinux-policy:devel" },
	},
	main_subs = { "main" },
	sub_backup = {
		main = {
			"${usrroot}/etc/selinux/config",
			"${usrroot}/etc/selinux/targeted/setrans.conf",
			"${usrroot}/etc/selinux/targeted/seusers",
			"${usrroot}/etc/selinux/targeted/contexts/files/file_contexts.local",
			"${usrroot}/etc/selinux/targeted/contexts/files/file_contexts.subs",
		},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "security", "selinux", "configuration" },
	sources = {
		{
			url = "https://github.com/fedora-selinux/selinux-policy/archive/" .. commit .. ".tar.gz",
			name = "selinux-policy-" .. commit .. ".tar.gz",
			sha512 = "33cf5d89b5942a02c37c70c047308f3f18d65ec461767dde2be5d5a59894d5b6537ba5df57590510ef1fb6b9facc503ae75155b16c5fee6d681a4b07761e70ef",
		},
		{
			url = "https://github.com/containers/container-selinux/archive/v" .. container .. ".tar.gz",
			name = "container-selinux-" .. container .. ".tar.gz",
			sha512 = "e67d88f2ba005744d33d6b91a7c4c389b5359a8125addff7adbb9360c37e2ce2a9df0f817baf6f771c761e4f6c1595fe389aed13c9a4a81becf740b5a4f29034",
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/checkpolicy",
					"zoi:@core/gawk",
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/policycoreutils",
					"zoi:@core/python",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/libselinux",
			"zoi:@core/python/setools",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/policycoreutils",
				},
			},
			dev = {
				required = {
					"zoi:@core/checkpolicy",
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/policycoreutils",
					"zoi:@core/python",
					"zoi:@core/selinux-policy",
				},
			},
		},
	},
})

-- Keeps the old labels' list, to find the files whose label changes, and the
-- number of changes to the policy: a build that had it as its own file takes it
-- along when it is replaced.
local save_state = [=[
if [ -f /var/lib/selinux/targeted/active/commit_num ]; then
	cp -p /var/lib/selinux/targeted/active/commit_num /run/selinux-policy-commit_num
fi
if [ -x /usr/bin/selinuxenabled ] && selinuxenabled; then
	contexts=/etc/selinux/targeted/contexts/files/file_contexts
	[ ! -f "$contexts" ] || cp "$contexts" /run/selinux-policy-contexts
fi
]=]

-- Puts local modules and settings (semodule, semanage) into the new policy,
-- loads it, and labels the files that get another label with it. This also
-- makes the files in /var/lib/selinux/targeted/active that package() leaves out.
local update_policy = [=[
if [ -f /run/selinux-policy-commit_num ]; then
	if [ -d /var/lib/selinux/targeted/active ] && [ ! -e /var/lib/selinux/targeted/active/commit_num ]; then
		cp -p /run/selinux-policy-commit_num /var/lib/selinux/targeted/active/commit_num
	fi
	rm -f /run/selinux-policy-commit_num
fi
if [ -x /usr/bin/semodule ] && [ -f /etc/selinux/targeted/contexts/files/file_contexts ]; then
	semodule --refresh -n -s targeted
	if selinuxenabled; then
		load_policy
		if [ -f /run/selinux-policy-contexts ]; then
			fixfiles -C /run/selinux-policy-contexts restore >/dev/null
		fi
	fi
fi
rm -f /run/selinux-policy-contexts
]=]

hooks({
	pre_upgrade = { save_state },
	post_install = { update_policy },
	post_upgrade = { update_policy },
})

local src = "selinux-policy-" .. commit
local container_src = "container-selinux-" .. container
local dev_files = { "usr/share/selinux/devel" }
-- Fedora's settings (its spec file), for the targeted policy.
local env = {
	SRC = src,
	CONTAINER = container_src,
	SETTINGS = "DISTRO=redhat UBAC=n DIRECT_INITRC=n MONOLITHIC=n MLS_CATS=1024 MCS_CATS=1024"
		.. " UNK_PERMS=allow NAME=targeted TYPE=mcs",
}

function prepare()
	once.run("prepared", function()
		-- With systemd-boot, systemd-bless-boot marks a good boot by renaming
		-- its entry on the EFI system partition, which this version forbids.
		-- Both from Fedora's selinux-policy, after 45.34 (commits
		-- 20218f34d3b7 and 53050a06b326): drop them with a version that has
		-- them.
		-- systemd-networkd and networkctl are one program, /usr/bin/networkctl,
		-- and the service starts it through a link, so it is that file whose
		-- label puts networkd into its domain. Fedora's pull request
		-- https://github.com/fedora-selinux/selinux-policy/pull/3608: drop it
		-- with a version that has it.
		sh.run(
			[[
			cp "$CONTAINER"/container.te "$CONTAINER"/container.if "$CONTAINER"/container.fc "$SRC/policy/modules/contrib/"
			cd "$SRC"
			patch -Np1 -i "$PKGLUADIR/patches/0001-confine-systemd-bless-boot.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0002-allow-systemd-bless-boot-to-rename-boot_t-files.patch"
			patch -Np1 -i "$PKGLUADIR/patches/0003-label-networkctl-as-systemd-networkd.patch"
		]],
			env
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			make -j"$(nproc)" $SETTINGS bare
			make -j"$(nproc)" $SETTINGS conf
			for f in booleans.conf modules.conf users; do
				install -m644 "dist/targeted/$f" "policy/$f"
			done
			# Fedora builds this one as a package of its own.
			printf '\ncontainer = module\n' >> policy/modules.conf
			make -j"$(nproc)" $SETTINGS base.pp
			make -j"$(nproc)" $SETTINGS modules
		]],
			env
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	sh.run(
		[[
		cd "$SRC"
		install -d "$ROOT/etc/selinux" "$ROOT/usr/share/selinux/targeted" "$ROOT/var/lib/selinux/targeted"
		make $SETTINGS DESTDIR="$ROOT" install
		make $SETTINGS DESTDIR="$ROOT" install-headers
		install -d "$ROOT/usr/share/selinux/devel"
		mv "$ROOT/usr/share/selinux/targeted/include" "$ROOT/usr/share/selinux/devel/include"
		install -m644 "$PKGLUADIR/files/Makefile.devel" "$ROOT/usr/share/selinux/devel/Makefile"
	]],
		env
	)
	if sub == "dev" then
		files.keep(dev_files)
	else
		sh.run(
			[[
			cd "$SRC"
			make $SETTINGS DESTDIR="$ROOT" install-appconfig
			# The kernel's policy, from all modules together.
			make $SETTINGS DESTDIR="$ROOT" SEMODULE="semodule -p $ROOT -X 100 " load
			etc="$ROOT/etc/selinux/targeted"
			install -m644 config/file_contexts.subs_dist "$etc/contexts/files/"
			python3 "$PKGLUADIR/files/parlex-contexts.py" "$etc/contexts/files/file_contexts" \
				"$PKGLUADIR/files/parlex.fc" | cat "$PKGLUADIR/files/parlex.cil" - > ../parlex.cil
			semodule -p "$ROOT" -X 100 -s targeted -i dist/permissivedomains.cil ../parlex.cil

			install -Dm644 "$PKGLUADIR/files/config" "$ROOT/etc/selinux/config"
			install -d "$etc/logins"
			install -m644 dist/targeted/setrans.conf dist/booleans.subs_dist "$etc/"
			install -m644 dist/customizable_types "$etc/contexts/"
			install -m644 "../$CONTAINER/container_u" "$etc/contexts/users/"
			install -Dm644 "../$CONTAINER/container_contexts" "$ROOT/usr/share/containers/selinux/contexts"
			touch "$etc/contexts/files/file_contexts.local" "$etc/contexts/files/file_contexts.subs"
			# What only the build needs: the modules are in /var/lib/selinux.
			rm -r "$ROOT/usr/share/selinux"
			rm -rf "$ROOT/var/lib/selinux/targeted/previous" "$ROOT/var/lib/selinux/final"
			# What semodule, semanage and setsebool -P write anew from the modules
			# and the local changes: here only the modules are the package's. The
			# hook makes these files right after the install; without the .linked
			# ones libsemanage always builds the policy again, and it counts the
			# changes from 0 without commit_num. The copies in /etc/selinux stay in
			# the package, as a computer has to start with them at any moment.
			cd "$ROOT/var/lib/selinux/targeted/active"
			rm -f ./*.linked commit_num file_contexts file_contexts.homedirs homedir_template \
				modules_checksum policy.kern seusers users_extra
			# Nothing new that changes on its own.
			left="$(find . -mindepth 1 -maxdepth 1 ! -name modules)"
			[ -z "$left" ] || {
				echo "not known whether semodule changes these: $left" >&2
				exit 1
			}
		]],
			env
		)
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "dev" then
		sh.run([[
			test -s "$ROOT/usr/share/selinux/devel/include/services/ssh.if"
			test -s "$ROOT/usr/share/selinux/devel/Makefile"
		]])
		return true
	end
	sh.run([[
		contexts="$ROOT/etc/selinux/targeted/contexts/files/file_contexts"
		# -t takes the mode of a kind of file, as a number: here a file's.
		label() {
			selabel_lookup -b file -f "$contexts" -k "$1" -t "${3:-32768}" | grep -qF ":$2:s0" || {
				echo "$1 is not $2" >&2
				exit 1
			}
		}
		label /etc/shadow shadow_t
		label /usr/bin/sshd sshd_exec_t
		label /usr/sbin/sshd sshd_exec_t
		label /usr/lib/libc.so.6 lib_t
		label /usr/lib/systemd/systemd init_exec_t
		label /usr/lib/systemd/systemd-bless-boot systemd_bless_boot_exec_t
		# systemd-networkd is a link to it.
		label /usr/bin/networkctl systemd_networkd_exec_t
		# Where Parlex Linux has them.
		label /usr/lib/ssh/sshd-session sshd_session_exec_t
		label /usr/lib/polkit-1/polkitd policykit_exec_t
		label /usr/lib/bluetooth/bluetoothd bluetooth_exec_t
		label /usr/lib/nm-dispatcher NetworkManager_dispatcher_exec_t
		label /usr/bin/podman container_runtime_exec_t
		# Programs, which have no dot in their names, but not libraries.
		label /usr/lib/gdm-wayland-session bin_t
		label /usr/lib/gdm-runtime-config xdm_exec_t
		label /usr/lib/virtiofsd bin_t
		label /usr/lib/kf6/kauth/plasma-setup-auth-helper bin_t
		label /usr/lib/os-release lib_t
		# The installer's swap file, and its directory on btrfs.
		label /swapfile swapfile_t
		label /swap/swapfile swapfile_t
		label /swap swapfile_t 16384

		policy="$(ls "$ROOT"/etc/selinux/targeted/policy/policy.*)"
		checkpolicy -b -M -o /dev/null "$policy"
		# systemd-bless-boot gets its domain, and may rename boot entries.
		sesearch -T -s init_t -t systemd_bless_boot_exec_t -c process "$policy" | grep -F systemd_bless_boot_t
		for type in dosfs_t boot_t; do
			sesearch -A -s systemd_bless_boot_t -t "$type" -c file -p rename "$policy" | grep -F rename
			sesearch -A -s systemd_bless_boot_t -t "$type" -c dir -p remove_name "$policy" | grep -F remove_name
		done
		# Both write systemd's log of its TPM measurements (files/parlex.cil).
		for domain in init_t systemd_pcrextend_t; do
			for perm in create write setattr lock; do
				sesearch -A -s "$domain" -t syslogd_var_run_t -c file -p "$perm" "$policy" | grep -F "$perm"
			done
			for perm in create write add_name; do
				sesearch -A -s "$domain" -t syslogd_var_run_t -c dir -p "$perm" "$policy" | grep -F "$perm"
			done
		done
		# Services with NoNewPrivileges=yes get their domains too.
		sesearch -A -s init_t -t avahi_t -c process2 -p nnp_transition "$policy" | grep -F nnp_transition
		# logind finds the swap file, to say whether the computer can hibernate.
		for domain in systemd_logind_t systemd_sleep_t; do
			sesearch -A -s "$domain" -t swapfile_t -c dir -p search "$policy" | grep -F search
			for perm in open read getattr ioctl; do
				sesearch -A -s "$domain" -t swapfile_t -c file -p "$perm" "$policy" | grep -F "$perm"
			done
		done
		# The hook makes the rest of it.
		test "$(ls "$ROOT/var/lib/selinux/targeted/active")" = modules
		semodule -p "$ROOT" -s targeted -l | grep -qx container
		semodule -p "$ROOT" -s targeted -l | grep -qx parlex
		grep -q '^__default__:unconfined_u' "$ROOT/etc/selinux/targeted/seusers"
	]])
	return true
end
