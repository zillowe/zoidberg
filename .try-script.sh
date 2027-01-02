PKGS='core/liburing core/libarchive core/libical core/libnghttp2 core/libnghttp3 core/libngtcp2 core/flex core/libmodplug core/libksba core/lcms2 core/libopenmpt core/iproute2 core/libslirp core/libdovi core/libvpl core/glib2 core/cmake'
set -uo pipefail
mkdir -p out
git config --system --add safe.directory '*' 2>/dev/null
zoi sync >/tmp/sync.log 2>&1 || { tail -20 /tmp/sync.log; exit 1; }
( while kill -0 $$; do rm -f /var/tmp/zoi-pure-*/usr/lib/lib*.la; sleep 1; done ) >/dev/null 2>&1 &
rc=0
for p in $PKGS; do
  n=${p##*/}; s=$(date +%s)
  if timeout 2400 zoi package build $p/$n.pkg.lua --pure --overwrite=/etc/os-release --test --platform linux-amd64 -o built > out/$n.log 2>&1; then echo "BUILD OK $p $(( $(date +%s)-s ))s"; else rc=1; echo "BUILD FAIL $p $(( $(date +%s)-s ))s"; tr '\r' '\n' < out/$n.log | grep -v 'Included fetch' | tail -n 45 | cut -c1-300; fi
  gzip -f out/$n.log
done
for f in built/*.zpa; do echo "$(stat -c %s "$f") ${f##*/}"; done
exit $rc
