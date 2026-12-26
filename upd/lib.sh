# A copy of the programs, that works when the system's own do not.
mkdir -p /sane /out; cp -a /usr /sane/usr
S() { local p=$1; shift; /sane/usr/lib/ld-linux-x86-64.so.2 --library-path /sane/usr/lib:/sane/usr/lib/systemd "/sane/usr/bin/$p" "$@"; }
snap() { S find / -xdev \( -path /proc -o -path /sys -o -path /dev -o -path /sane -o -path /out -o -path /tmp -o -path /builds -o -path /var/lib/zoi -o -path /var/cache -o -path /root \) -prune -o -printf '%y %p %l\n' | S sort > /out/$1.files; S find /etc -xdev -type f -exec /sane/usr/lib/ld-linux-x86-64.so.2 --library-path /sane/usr/lib /sane/usr/bin/sha256sum {} + 2>/dev/null | S sort -k2 > /out/$1.etc; }
Z=${Z:-zoi}
state() {
  echo "=== STATE $1"; snap "$1"
  echo "--- gone since before:"; S comm -23 /out/before.files /out/$1.files | S head -n 60; echo "count: $(S comm -23 /out/before.files /out/$1.files | S wc -l) gone, $(S comm -13 /out/before.files /out/$1.files | S wc -l) new"
  echo "--- /etc differs:"; S diff /out/before.etc /out/$1.etc | S head -n 60
  echo "--- zoisave:"; S find /etc /usr /var -xdev -name '*.zoi*' -not -path '/var/lib/zoi/*' | S head -n 40
  echo "--- programs:"; for c in "sh -c true" "ls /" "ldconfig -p" "getent passwd root" "getent hosts localhost" "getent services https" "curl --version" "gpg --version" "systemctl --version" "dbus-daemon --version" "p11-kit --version" "zoi --version"; do $c >/dev/null 2>/out/err && echo "ok   $c" || echo "FAIL $c: $(</out/err)"; done
  echo "--- dangling links in /usr /etc /bin /lib:"; S find /usr /etc /bin /lib /lib64 /sbin -xdev -xtype l 2>/dev/null | S sort > /out/$1.dangling; S wc -l /out/$1.dangling; [ -f /out/before.dangling ] && S comm -13 /out/before.dangling /out/$1.dangling | S head -n 30
  echo "--- missing libraries:"; S find /usr/bin /usr/lib -maxdepth 1 -type f 2>/dev/null | while read -r f; do o=$(ldd "$f" 2>/dev/null); case $o in *"not found"*) echo "$f: $(S grep 'not found' <<<"$o" | S tr -s '\t\n ' ' ')";; esac; done > /out/$1.libs; S head -n 30 /out/$1.libs
  echo "--- affected packages:"; $Z list > /out/$1.list 2>&1; S grep -E ' (zoi|dbus|pinentry|bash|acl|attr|p11-kit|filesystem|glibc|linux-api-headers|brotli|audit)(:| )' /out/$1.list | S cut -c1-110
  S wc -l /out/$1.list
}
run() { echo "\$ $*"; "$@" > >(S tee -a /out/run.log) 2>&1; echo "rc=$?"; }
snap before; S find /usr /etc /bin /lib /lib64 /sbin -xdev -xtype l 2>/dev/null | S sort > /out/before.dangling
rel() { curl -fsSL --retry 5 https://gitlab.com/zillowe/zillwen/zusty/zoi/-/releases/Prod-Release-$1/downloads/zoi-linux-amd64.tar.zst -o /tmp/z.tar.zst; mkdir -p /tmp/z; tar -xf /tmp/z.tar.zst -C /tmp/z; Z=$(S find /tmp/z -type f -name zoi | S head -n 1); }
