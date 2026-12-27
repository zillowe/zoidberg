# whole.sh WITH HOW: packages with several main_subs, installed in one piece by
# the Zoi WITH and updated by the new one: as "root", after WITH itself split
# them ("lost"), or as a "user" with sudo.
set +e; set -o pipefail; . ren/lib.sh
zoi_new; ZO=$ZN; [ "$1" = new ] || rel "$1"; $ZO --version
tree old main && tree new try/next-renames || exit 1
# The last recipe audit had in one piece.
git init -q /w/a && git -C /w/a fetch -q --depth 1 "$G" 228e657888d087d40f372ed6b7772310241a9373 && git -C /w/a show FETCH_HEAD:core/audit/audit.pkg.lua > /w/old/core/audit/audit.pkg.lua || exit 1
python3 ren/whole.py make /w/old /w/new || exit 1
printf 'ID=parlex\nID_LIKE=zoios\nNAME=Parlex\n' > /w/os-release
export WHOLES=/w/wholes.json; serve
P="$(python3 -c 'import json;print(*json.load(open("/w/wholes.json")))')"
R=/w/r; mkdir -p $R/etc; cp /w/os-release $R/etc/
new() { "$ZN" --root $R "$@"; }; old() { "$ZO" --root $R "$@"; }
if [ "$2" = user ]; then
  # In this system itself, as a user would.
  R=; cp --remove-destination /w/os-release /etc/os-release; useradd -m u; echo 'u ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/u
  # Root's sudo would say that root is the one who asks.
  as_u() { sudo -u u -H env -u SUDO_USER -u SUDO_UID -u SUDO_GID -u SUDO_COMMAND "$@"; }
  new() { as_u "$ZN" "$@"; }; old() { as_u "$ZO" "$@"; }
  P="$P @core/linux-api-headers $(python3 ren/pick.py /w/old /w/new 2>/dev/null | awk '$1=="DEPENDENT"{print $2}' | head -n 4 | tr '\n' ' ')"
  usem() { local d; for d in /etc/zoi /root/.zoi/pkgs /root/.config/zoi /home/u/.zoi/pkgs /home/u/.config/zoi; do mkdir -p $d; printf 'default_registry:\n  handle: zoidberg\n  url: /w/%s\n' "$1" > $d/config.yaml; done; chown -R u /home/u; "$ZN" sync --force > "$OUT/sync-$1.log" 2>&1; echo "root sync $1: rc=$?"; new sync --force > "$OUT/usync-$1.log" 2>&1; echo "user sync $1: rc=$?"; tail -n 3 "$OUT/usync-$1.log"; }
  usem old
  "$ZN" install --scope system --yes @core/bash > "$OUT/first.log" 2>&1; echo "first package: rc=$?"
else
  usem() { use $R "$1" "$ZN"; }; use $R old "$ZO"
fi
echo "== install $P"
for p in $P; do old install --scope system --yes "$p" >> "$OUT/install.log" 2>&1 || { echo "NOT INSTALLED $p"; tail -n 5 "$OUT/install.log"; }; done
python3 ren/state.py "$R" "$OUT/before.json"
usem new
if [ "$2" = lost ]; then
  echo "== update by $1"; old update --all --yes > "$OUT/lost.log" 2>&1; echo "rc=$?"; tail -n 6 "$OUT/lost.log"
  python3 ren/state.py "$R" "$OUT/lost.json"
  cp "$R"/var/lib/zoi/*lock* "$OUT/" 2>/dev/null; ls -l "$R"/var/lib/zoi/pkgs/store/*-{apparmor,bind,gdb,qemu,ntfs-3g} > "$OUT/lost.store"
  echo "== list, doctor and uninstall in that state (a copy)"
  cp -a "$R" /w/l; l() { "$ZN" --root /w/l "$@"; }
  l list > "$OUT/lost.list" 2>&1; echo "list rc=$?"
  for p in apparmor audit bind gdb ntfs-3g qemu; do grep -E "[^a-z0-9-]$p[^a-z0-9-]" "$OUT/lost.list" | head -n 1 | grep . || echo "PROBLEM not listed: $p" | tee -a "$OUT/check0"; done
  l doctor > "$OUT/lost.doctor" 2>&1; echo "doctor rc=$?"; grep -vE 'Registry: .*Local: ' "$OUT/lost.doctor" | head -n 60
  grep -q 'recorded but missing' "$OUT/lost.doctor" && echo "PROBLEM doctor: recorded but missing" | tee -a "$OUT/check0"
  l uninstall --scope system --yes @core/gdb > "$OUT/lost.uninstall" 2>&1; rc=$?; echo "uninstall rc=$rc"; tail -n 12 "$OUT/lost.uninstall"
  [ $rc = 0 ] || echo "PROBLEM uninstall failed" | tee -a "$OUT/check0"
  { ls /w/l/usr/share/standin | grep -E '^core_gdb(\.|$)'; ls -d /w/l/var/lib/zoi/pkgs/store/*-gdb; grep -rl --include='*.lock' 'core/gdb' /w/l/var/lib/zoi /w/l/etc/zoi; l list 2>/dev/null | grep -E '[^a-z0-9-]gdb[^a-z0-9-]'; } 2>/dev/null | sed 's/^/PROBLEM left after the uninstall: /' | tee -a "$OUT/check0"
  l doctor > "$OUT/lost.doctor2" 2>&1; echo "doctor after it rc=$?"; grep -n gdb "$OUT/lost.doctor2"
fi
echo "== update"; new update --all --yes > "$OUT/update.log" 2>&1; echo "rc=$?"; grep -aE 'rror|arning|cannot|in one piece|left of' "$OUT/update.log" | cut -c1-300 | sort | uniq -c | sort -rn | head -n 40; tail -n 12 "$OUT/update.log"
python3 ren/state.py "$R" "$OUT/after.json"
python3 ren/check.py /w/old /w/new "$OUT/before.json" "$OUT/after.json" | grep -v '^not installed' | tee "$OUT/check"
cat "$OUT/check0" >> "$OUT/check" 2>/dev/null
new doctor > "$OUT/after.doctor" 2>&1; grep -q 'recorded but missing' "$OUT/after.doctor" && echo "PROBLEM doctor after the update: recorded but missing" | tee -a "$OUT/check"
python3 ren/whole.py check /w/new "$R" "$OUT/before.json" "$OUT/after.json" | tee -a "$OUT/check"
echo "== again"; new update --all --yes 2>&1 | tail -n 5 | tee "$OUT/again"; grep -q 'up to date' "$OUT/again" || echo "PROBLEM there was something left" | tee -a "$OUT/check"
echo "== uninstall"; new uninstall --scope system --yes @core/audit:main @core/audit:rules 2>&1 | tail -n 5
ls "$R/usr/share/standin" | grep -E '^core_audit(\.main|\.rules|\.gone)?$' | sed 's/^/PROBLEM still there: /' | tee -a "$OUT/check"
[ "$2" = user ] && { echo "== sudo"; stat -c '%U %n' /var/lib/zoi/pkgs/store/* | awk '{print $1}' | sort | uniq -c; }
! grep '^PROBLEM ' "$OUT/check"
