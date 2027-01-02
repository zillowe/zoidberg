PKGS='core/libunwind core/libpwquality core/coreutils core/git'
id bin; getent group 1 bin daemon; head -30 /etc/group
mkdir -p /tmp/v; (cd /tmp/v; B=https://www.kernel.org/pub/software/scm/git; curl -sSfLO $B/git-2.98.0.tar.xz; curl -sSfLO $B/git-2.98.0.tar.sign
echo 'e47d8a27b093a7f1c3bb7dd0b11af9a9f187b14b62349033f45e7e3c7ad15725  git-2.98.0.tar.xz' | sha256sum -c
curl -sSf 'https://keyserver.ubuntu.com/pks/lookup?op=get&options=mr&search=0x96E07AF25771955980DAD10020D04E5A713660A7' | gpg -q --batch --import 2>/dev/null
xz -dc git-2.98.0.tar.xz > git-2.98.0.tar; gpg --batch --verify git-2.98.0.tar.sign git-2.98.0.tar 2>&1 | grep -E 'signature|fingerprint'); rm -rf /tmp/v
set -uo pipefail
mkdir -p out
git config --system --add safe.directory '*' 2>/dev/null
zoi sync >/tmp/sync.log 2>&1 || { tail -20 /tmp/sync.log; exit 1; }
( while kill -0 $$; do rm -f /var/tmp/zoi-pure-*/usr/lib/lib*.la; sleep 1; done ) >/dev/null 2>&1 &
rc=0
for p in $PKGS; do
  n=${p##*/}; s=$(date +%s)
  if timeout 3200 zoi package build $p/$n.pkg.lua --pure --overwrite=/etc/os-release --test --platform linux-amd64 -o built > out/$n.log 2>&1; then echo "BUILD OK $p $(( $(date +%s)-s ))s"; else rc=1; echo "BUILD FAIL $p $(( $(date +%s)-s ))s"; tr '\r' '\n' < out/$n.log | grep -v 'Included fetch' | tail -n 45 | cut -c1-300; fi
  gzip -f out/$n.log
done
for f in built/*.zpa; do echo "$(stat -c %s "$f") ${f##*/}"; done
exit $rc
