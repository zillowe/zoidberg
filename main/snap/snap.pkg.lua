local version = ZOI.VERSION or "2.78"
local revision = "1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball with the vendored Go modules (a GitHub release
-- asset; it is not signed). Its sha256,
-- 197d5e5870ae7f3681276cea37339d5ee528ddfaf47f53509f858fdad46e4aed, is the
-- one in AUR's PKGBUILD of snapd 2.78 and the digest GitHub shows for it;
-- the sha512 was computed from that file.
local sha512 =
	"fdefa60aa0b713cb154421064414b11d1f29216adb9d69c46b0b92659e654cb57fdd6516123e0fe5e87467564ef2d23d5ad56d6d46d90c24107b02b6406abe8f"

-- snapd, which installs and runs the applications of Canonical's Snap Store.
-- Named after its command, as `zoi uninstall` goes by the package's name.
-- Built as Arch Linux's PKGBUILD in the sources and Fedora's snapd.spec do:
-- - snaps are mounted in /var/lib/snapd/snap; /snap is a link to it, which
--   snaps with classic confinement need.
-- - no re-execution: the snapd here is the one that runs, not one from the
--   snapd snap (upstream does that only on Debian and Ubuntu).
-- - snapctl (snap-exec), snap-update-ns and snap-gdbserver-shim are static:
--   they run inside of the snaps, where our libraries are not.
-- - snap-confine has the capabilities of upstream's
--   snap-confine.v2-only.caps instead of setuid root, as Fedora.
-- - the units, scripts and settings of Ubuntu Core are left out.
--
-- What keeps a snap in its sandbox:
-- - AppArmor, when it is on. snapd says "partial" even so, as the kernel has
--   network_v8 and network_v9 and not Ubuntu's old `network`. The rules for
--   Unix sockets and D-Bus only work with /etc/apparmor.d/abi/5.0: without
--   that file snapd takes 3.0 and they are left out silently. And without a
--   loaded profile snap-confine refuses to start snaps for users. So the
--   profiles (and the parser with them) are required, not optional. That
--   does not turn AppArmor on: the kernel command line does, by `security`
--   in system.lua, and apparmor.service is skipped without it.
-- - With SELinux, Parlex's default, only the mount namespaces, seccomp and
--   the device cgroup: snapd has no SELinux rules for snaps. Its policy
--   module (snappy) is needed all the same, as snaps are mounted with its
--   snappy_snap_t. It is in /usr/share/selinux/packages/targeted; the hooks
--   load it, and again for a policy installed later (snap-selinux).
--
-- Removing the package keeps the snaps and their data: files/zoi-snap-mgmt
-- stops and unmounts them, puts what snapd wrote in /etc aside, and brings
-- it back when the package is installed again. To delete everything, run
-- `/usr/lib/snapd/snap-mgmt --purge` as root before.

metadata({
	name = "snap",
	repo = "main",
	version = version,
	revision = revision,
	debug = { sub_package = true },
	description = "Service and tools for snaps, applications from the Snap Store",
	website = "https://snapcraft.io",
	git = "https://github.com/canonical/snapd",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Canonical and the snapd contributors",
		website = "https://snapcraft.io",
	},
	bins = { "snap", "snapctl" },
	provides = { "snapd" },
	backup = { "${usrroot}/etc/default/snapd" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "snap" },
		hints = { dnf = "snapd", apt = "snapd" },
	},
	tags = { "go", "c", "sandbox", "container", "desktop", "package-manager", "snap" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
	},
	sources = {
		{
			url = "https://github.com/canonical/snapd/releases/download/" .. version .. "/snapd_" .. version .. ".vendor.tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/apparmor:dev",
					"zoi:@core/autoconf",
					"zoi:@core/autoconf-archive",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/go",
					"zoi:@core/libcap",
					"zoi:@core/libseccomp",
					"zoi:@core/libselinux",
					"zoi:@core/m4",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					-- The manual pages (rst2man).
					"zoi:@core/python/docutils",
					-- The policy module is built with its Makefile.
					"zoi:@core/selinux-policy:devel",
					"zoi:@core/systemd",
					-- xfs/xqm.h
					"zoi:@core/xfsprogs",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/apparmor",
			"zoi:@core/apparmor:profiles",
			"zoi:@core/binutils",
			"zoi:@core/file",
			"zoi:@core/policycoreutils",
			"zoi:@core/selinux-policy",
			"zoi:@core/systemd",
		},
	},
	runtime = {
		required = {
			-- See above: not optional, and it does not turn AppArmor on.
			"zoi:@core/apparmor",
			"zoi:@core/apparmor:libs",
			"zoi:@core/apparmor:profiles",
			"zoi:@core/bash",
			"zoi:@core/ca-certificates",
			"zoi:@core/coreutils",
			"zoi:@core/findutils",
			"zoi:@core/gawk",
			"zoi:@core/glibc",
			"zoi:@core/kmod",
			"zoi:@core/libcap",
			"zoi:@core/libseccomp",
			"zoi:@core/libselinux",
			-- ssh-keygen, for the key snapd makes for the computer
			"zoi:@core/openssh",
			"zoi:@core/policycoreutils",
			"zoi:@core/polkit",
			"zoi:@core/shadow",
			"zoi:@core/systemd",
			"zoi:@core/systemd:libs",
			"zoi:@core/tar",
			"zoi:@core/util-linux",
			"zoi:@extra/squashfs-tools",
			"zoi:@main/desktop-file-utils",
			"zoi:@main/xdg-utils",
		},
		optional = {
			"zoi:@core/gnupg: signing your own snaps (snap sign)",
			"zoi:@main/xdg-desktop-portal: file choosers and links in snaps",
		},
	},
})

-- snapd.service too, not only its socket: at each start it brings the rules
-- of the installed snaps in line with the system (AppArmor turned on), and
-- it updates snaps. Without a snap it stops again by itself.
-- snapd.apparmor.service loads the snaps' rules at boot, and is skipped
-- without AppArmor.
service({
	units = {
		systemd = { "snapd.socket", "snapd.service", "snapd.apparmor.service" },
	},
	run_at_load = true,
})

hooks({
	post_install = {
		"/usr/lib/snapd/zoi-snap-mgmt setup",
		"/usr/lib/snapd/zoi-snap-mgmt resume",
	},
	post_upgrade = { "/usr/lib/snapd/zoi-snap-mgmt setup" },
	pre_remove = { "/usr/lib/snapd/zoi-snap-mgmt suspend" },
})

local env = { SRC = "snapd-" .. version, VER = version .. "-" .. revision }
-- The variables of the Makefiles in data/, for building and installing.
local data = [[
	data_make() {
		make -C data BINDIR=/usr/bin LIBEXECDIR=/usr/lib \
			SYSTEMDSYSTEMUNITDIR=/usr/lib/systemd/system \
			SNAPD_ENVIRONMENT_FILE=/etc/default/snapd \
			USE_CANONICAL_SNAP_MOUNT_DIR=false USE_ALT_SNAP_MOUNT_DIR=true "$@"
	}
]]

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			# The labels are written for Fedora's directories.
			sed -i -e 's|^/usr/libexec/snapd/|/usr/lib/snapd/|' \
				-e 's|^/etc/sysconfig/snapd|/etc/default/snapd|' data/selinux/snappy.fc
			grep -q '^/etc/default/snapd' data/selinux/snappy.fc
			if grep -E 'libexec|sysconfig' data/selinux/snappy.fc; then exit 1; fi
		]],
			env
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			data
				.. [[
			export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOTOOLCHAIN=local GOPROXY=off
			export CGO_ENABLED=1 CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}"
			out="$PWD/go-build"
			cd "$SRC"
			# Zoi splits the debug information off itself, so no -s -w.
			cat > snapd.defines.mk <<EOT
prefix = /usr
bindir = /usr/bin
sbindir = /usr/bin
libexecdir = /usr/lib
mandir = /usr/share/man
datadir = /usr/share
localstatedir = /var
sharedstatedir = /var/lib
unitdir = /usr/lib/systemd/system
builddir = $out
with_core_bits = 0
with_alt_snap_mount_dir = 1
with_apparmor = 1
with_testkeys = 0
with_vendor = 1
with_static_pie = 0
EXTRA_GO_BUILD_FLAGS = -trimpath
EXTRA_GO_LDFLAGS = -linkmode external -extldflags '${LDFLAGS:-}'
EXTRA_GO_STATIC_LDFLAGS = -linkmode external -extldflags '${LDFLAGS:-} -static'
EOT
			DPKG_PARSECHANGELOG="" ./mkversion.sh "$VER"
			make -f packaging/snapd.mk SNAPD_DEFINES_DIR="$PWD" all
			data_make all
			(
				cd cmd
				autoreconf -fi
				# The unit tests need GLib and turn -Werror on.
				./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var \
					--libexecdir=/usr/lib/snapd \
					--with-snap-mount-dir=/var/lib/snapd/snap \
					--enable-apparmor --enable-selinux \
					--enable-nvidia-biarch --enable-merged-usr \
					--without-unit-tests
				make -j"$(nproc)"
			)
			make -C data/selinux NAME=targeted snappy.pp
		]],
			env
		)
	end)
end

function package()
	sh.run(
		data
			.. [[
		cd "$SRC"
		data_make DESTDIR="$ROOT" install
		make -C cmd DESTDIR="$ROOT" install
		make -f packaging/snapd.mk SNAPD_DEFINES_DIR="$PWD" DESTDIR="$ROOT" install

		lib="$ROOT/usr/lib/snapd"
		units="$ROOT/usr/lib/systemd"
		install -m644 data/info "$lib/info"
		install -m755 data/completion/bash/complete.sh data/completion/bash/etelpmoc.sh "$lib/"
		install -m755 "$PKGLUADIR/files/zoi-snap-mgmt" "$lib/"
		# A program instead of the link: SELinux tells `snap` from the service
		# by its label.
		rm "$ROOT/usr/bin/snap"
		install -m755 cmd/snap-cli-wrap/snap-cli-wrap "$ROOT/usr/bin/snap"
		install -Dm644 data/selinux/snappy.pp "$ROOT/usr/share/selinux/packages/targeted/snappy.pp"
		install -Dm644 /dev/stdin "$ROOT/etc/default/snapd" <<'EOT'
# Environment variables of snapd, for example a proxy:
#https_proxy=http://proxy.example.com:3128
EOT
		# For each user's session, as a user cannot be asked to enable it.
		install -d "$units/user/sockets.target.wants"
		ln -s ../snapd.session-agent.socket "$units/user/sockets.target.wants/"

		# Only for Ubuntu Core.
		rm -f "$lib/snapd.core-fixup.sh" "$lib/system-shutdown" "$lib/snap-gpio-helper" \
			"$units"/system/snapd.{failure,autoimport,system-shutdown,core-fixup,recovery-chooser-trigger,snap-repair}.service \
			"$units/system/snapd.snap-repair.timer" "$units/system/snapd.gpio-chardev-setup.target"
		sed -i '/^OnFailure=snapd.failure.service$/d' "$units/system/snapd.service"

		# snapd makes these files; ours would be empty ones.
		state="$ROOT/var/lib/snapd"
		rm -f "$state/state.json" "$state/system-key" "$state/snap/README" "$ROOT"/var/cache/snapd/*
		# 0111 cannot be read by the archive's builder; zoi-snap-mgmt sets it.
		chmod 755 "$state/void"
		install -d "$ROOT/var/snap"
		ln -s var/lib/snapd/snap "$ROOT/snap"
	]],
		env
	)
	zsetcap(
		"${usrroot}/usr/lib/snapd/snap-confine",
		"cap_chown,cap_dac_override,cap_dac_read_search,cap_fowner,cap_sys_chroot,cap_sys_ptrace,cap_sys_admin,cap_sys_resource=p"
	)
	zcp("${pkgluadir}/hooks/snap-selinux.hook.yaml", "${pkgstore}/hooks/snap-selinux.hook.yaml")
	zshell(env.SRC .. "/data/completion/bash/snap", "bash")
	zshell(env.SRC .. "/data/completion/zsh/_snap", "zsh")
	zlicense(env.SRC .. "/COPYING")
end

-- Upstream's Go tests (thousands, which mock a whole system) are not run; its
-- checks of the build are, and what is ours: the units, the policy module,
-- the AppArmor profile and zoi-snap-mgmt.
function test()
	sh.run(
		[[
		lib="$ROOT/usr/lib/snapd"
		(
			cd "$SRC"
			# Static programs, and the Snap Store's keys but no test keys.
			make -f packaging/snapd.mk SNAPD_DEFINES_DIR="$PWD" DESTDIR="$ROOT" \
				check-static-binaries check-trusted-account-keys
			# The capabilities in package() are upstream's.
			grep -qx 'cap_chown,cap_dac_override,cap_dac_read_search,cap_fowner,cap_sys_chroot,cap_sys_ptrace,cap_sys_admin,cap_sys_resource=p' \
				cmd/snap-confine/snap-confine.v2-only.caps
		)
		for f in snapctl snap-exec snap-update-ns snap-gdbserver-shim; do
			test -x "$lib/$f"
			readelf -lW "$lib/$f" > headers.txt
			if grep INTERP headers.txt; then
				echo "$f is not static" >&2
				exit 1
			fi
		done

		# The programs start. Without the service `snap` only knows itself.
		(exec -a snap "$lib/snapd" version) > output.txt
		grep -E "^snap +$VER" output.txt
		"$lib/snap-confine" --version | grep -F snap-confine
		"$lib/snap-seccomp" version-info
		echo '@unrestricted' > seccomp.src
		"$lib/snap-seccomp" compile seccomp.src seccomp.bin
		test -s seccomp.bin
		# These two have nothing to work on here, and say so.
		"$lib/snap-update-ns" --help > output.txt 2>&1 || true
		grep -F 'cannot update snap namespace' output.txt
		"$lib/snapctl" --help > output.txt 2>&1 || true
		grep . output.txt
		grep -qx "VERSION=$VER" "$lib/info"
		test -s "$ROOT/usr/share/man/man8/snap.8"
		test -s "$ROOT/usr/share/man/man8/snap-confine.8"

		test "$(readlink "$ROOT/snap")" = var/lib/snapd/snap
		grep -F '/var/lib/snapd/snap/bin' "$ROOT/usr/lib/environment.d/990-snapd.conf"
		(
			PATH=/usr/bin XDG_DATA_DIRS=
			. "$ROOT/etc/profile.d/snapd.sh"
			test "$PATH" = /usr/bin:/var/lib/snapd/snap/bin
			test "$XDG_DATA_DIRS" = /usr/local/share:/usr/share:/var/lib/snapd/desktop
		)

		# The units, in a root with the programs they run and systemd's units.
		rm -rf verify
		mkdir -p verify/usr/bin verify/usr/lib/systemd verify/etc
		ln -s usr/lib verify/lib
		cp -a /usr/lib/systemd/system /usr/lib/systemd/user verify/usr/lib/systemd/
		cp -a "$ROOT/usr/lib/systemd/." verify/usr/lib/systemd/
		cp -a "$ROOT/usr/lib/snapd" verify/usr/lib/
		cp -a "$ROOT/usr/bin/snap" verify/usr/bin/
		if grep -rE 'snapd.(failure|autoimport|core-fixup)' verify/usr/lib/systemd/system/snapd.*; then
			echo "a unit needs one that is left out" >&2
			exit 1
		fi
		systemd-analyze verify --root="$PWD/verify" --man=no --recursive-errors=no \
			snapd.socket snapd.service snapd.apparmor.service snapd.seeded.service snapd.mounts.target
		test -e "$ROOT/usr/lib/systemd/user/sockets.target.wants/snapd.session-agent.socket"

		# The profile of snap-confine, with the features snapd uses.
		profile="$ROOT/etc/apparmor.d/usr.lib.snapd.snap-confine"
		grep -F '/usr/lib/snapd/snap-confine' "$profile"
		mkdir -p aa-include
		sed 's|#include "/var/lib/snapd/apparmor/snap-confine"||' "$profile" > aa-include/snap-confine
		apparmor_parser --policy-features /etc/apparmor.d/abi/5.0 -QKS aa-include/snap-confine > /dev/null

		# The module goes into a copy of the policy, and labels our files.
		rm -rf policy
		mkdir -p policy/etc policy/var/lib
		cp -a /etc/selinux policy/etc/
		cp -a /var/lib/selinux policy/var/lib/
		semodule -p "$PWD/policy" -n -s targeted -X 200 -i "$ROOT/usr/share/selinux/packages/targeted/snappy.pp"
		semodule -p "$PWD/policy" -s targeted -lfull | grep -E '^200 +snappy '
		contexts=policy/etc/selinux/targeted/contexts/files/file_contexts
		label() {
			selabel_lookup -b file -f "$contexts" -k "$1" -t file | grep -qF ":$2:s0" || {
				echo "$1 is not $2" >&2
				exit 1
			}
		}
		label /usr/bin/snap snappy_cli_exec_t
		label /usr/lib/snapd/snapd snappy_exec_t
		label /usr/lib/snapd/snap-confine snappy_confine_exec_t
		label /etc/default/snapd snappy_config_t
		label /var/lib/snapd/state.json snappy_var_lib_t

		bash "$PKGLUADIR/files/test-snap-mgmt.sh" "$lib/zoi-snap-mgmt"
	]],
		env
	)
	return true
end
