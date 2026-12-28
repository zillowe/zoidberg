#!/bin/bash
# Tests zoi-snap-mgmt ($1) in a made-up root with a systemctl, umount and
# udevadm that only write down what they are asked to do. Changes nothing
# outside of a temporary directory.
set -eu
tool="$(realpath "$1")"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
root="$work/root"
log="$work/log"
mkdir -p "$work/bin"
for name in systemctl umount udevadm; do
	printf '#!/bin/bash\nprintf "%%s\\n" "%s $*" >> "%s"\n' "$name" "$log" > "$work/bin/$name"
done
chmod +x "$work"/bin/*
export PATH="$work/bin:$PATH" SNAP_MGMT_ROOT="$root" SNAP_MGMT_MOUNTINFO="$work/mountinfo"

fail() {
	echo "test-snap-mgmt: $*" >&2
	[ ! -f "$log" ] || cat "$log" >&2
	exit 1
}
logged() {
	grep -qF -- "$1" "$log" || fail "not done: $1"
}
tree() {
	(cd "$root" && find etc usr var -path var/lib/snapd/void -prune -o ! -type d -printf '%p %l\n' | sort)
}

units="$root/etc/systemd/system"
mkdir -p "$units"/{multi-user.target.wants,snapd.mounts.target.wants} \
	"$root"/etc/{udev/rules.d,dbus-1/system.d} "$root/usr/share/polkit-1/actions" \
	"$root/etc/systemd/user" "$root/tmp" \
	"$root"/run/{systemd/system,snapd/ns} "$root"/var/lib/snapd/{void,snaps,snap/my-app/7} "$root/var/snap/my-app/common"
mount='var-lib-snapd-snap-my\x2dapp-7.mount'
echo '[Mount]' > "$units/$mount"
ln -s "/etc/systemd/system/$mount" "$units/multi-user.target.wants/$mount"
ln -s "/etc/systemd/system/$mount" "$units/snapd.mounts.target.wants/$mount"
echo '[Service]' > "$units/snap.my-app.daemon.service"
ln -s /etc/systemd/system/snap.my-app.daemon.service "$units/multi-user.target.wants/"
echo '[Service]' > "$units/snap.my-app.off.service"
echo '[Service]' > "$units/other.service"
ln -s /etc/systemd/system/other.service "$units/multi-user.target.wants/"
echo rule > "$root/etc/udev/rules.d/70-snap.my-app.rules"
echo rule > "$root/etc/udev/rules.d/70-other.rules"
echo policy > "$root/etc/dbus-1/system.d/snap.my-app.daemon.conf"
echo data > "$root/var/snap/my-app/common/data"
echo snap > "$root/var/lib/snapd/snaps/my-app_7.snap"
echo '{}' > "$root/var/lib/snapd/state.json"
touch "$root/run/snapd/ns/my-app.mnt"
cat > "$work/mountinfo" <<EOT
20 1 0:1 / / rw - btrfs /dev/sda rw
21 20 7:0 / $root/var/lib/snapd/snap/my-app/7 ro - squashfs /dev/loop0 ro
22 20 0:4 /snapd/ns $root/run/snapd/ns rw - tmpfs tmpfs rw
23 22 0:4 mnt:[1] $root/run/snapd/ns/my-app.mnt rw - nsfs nsfs rw
EOT

"$tool" setup
[ "$(stat -c %a "$root/tmp/snap-private-tmp")" = 700 ] || fail "the mode of snap-private-tmp"
[ "$(stat -c %a "$root/var/lib/snapd/void")" = 111 ] || fail "the mode of void"
"$tool" setup
tree > "$work/before"

"$tool" suspend
logged 'systemctl stop -- snap.my-app.daemon.service snap.my-app.off.service'
logged "systemctl stop -- $mount"
logged "umount -l -- $root/var/lib/snapd/snap/my-app/7"
logged "umount -l -- $root/run/snapd/ns/my-app.mnt"
[ "$(grep -n 'umount.*ns$' "$log" | cut -d: -f1)" -gt "$(grep -n 'umount.*my-app.mnt' "$log" | cut -d: -f1)" ] ||
	fail "the order of the mounts"
logged 'systemctl daemon-reload'
left="$(find "$root/etc" "$root/usr" -name '*snap*' ! -type d)"
[ -z "$left" ] || fail "left behind: $left"
[ ! -d "$units/snapd.mounts.target.wants" ] || fail "an empty directory is left"
for f in etc/systemd/system/other.service etc/systemd/system/multi-user.target.wants/other.service \
	etc/udev/rules.d/70-other.rules var/snap/my-app/common/data \
	var/lib/snapd/snaps/my-app_7.snap var/lib/snapd/state.json; do
	[ -e "$root/$f" ] || [ -L "$root/$f" ] || fail "$f is gone"
done

: > "$log"
"$tool" resume
tree | diff "$work/before" - || fail "resume did not bring everything back"
[ ! -e "$root/var/lib/snapd/zoi-saved" ] || fail "zoi-saved is left"
logged 'systemctl daemon-reload'
logged "systemctl start -- $mount"
logged 'systemctl start --no-block -- snap.my-app.daemon.service'
! grep -q 'start.*off.service' "$log" || fail "a disabled service was started"

# Without any snap, and without a running systemd.
rm -rf "$root"
mkdir -p "$root"/etc/systemd/{system,user} "$root/var/lib/snapd"
: > "$log"
"$tool" suspend
"$tool" resume
[ ! -s "$log" ] || fail "something was done without a running systemd"
echo "test-snap-mgmt: passed"
