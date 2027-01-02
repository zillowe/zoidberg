PKGS='core/libsepol core/libselinux core/checkpolicy core/libsemanage core/secilc core/python/setools core/policycoreutils core/selinux-policy core/spirv-headers core/spirv-tools core/glslang'
set -uo pipefail
mkdir -p out built
git config --system --add safe.directory '*' 2>/dev/null
zoi sync >/tmp/sync.log 2>&1 || { tail -20 /tmp/sync.log; exit 1; }
zoi install @core/base:dev --scope system --yes --overwrite '*' > out/base.log 2>&1 || { echo BASE FAIL; tail -15 out/base.log; exit 1; }
hash -r; rc=0
for p in $PKGS; do
  n=${p##*/}; s=$(date +%s); rm -rf b; mkdir b
  zoi install --build-deps-only "@$p" --scope system --yes --overwrite '*' > out/$n.deps.log 2>&1 || { echo "DEPS FAIL $p"; tail -12 out/$n.deps.log | cut -c1-250; }
  rm -f /usr/lib/lib*.la; hash -r
  if timeout 1500 zoi package build $p/$n.pkg.lua --method native --yes --test --platform linux-amd64 -o b > out/$n.log 2>&1; then
    echo "BUILD OK $p $(( $(date +%s)-s ))s"
    for f in b/*.zpa; do case $f in *.debug.zpa) continue;; esac
      zoi package install "$f" --scope system --yes >> out/$n.inst.log 2>&1 || { echo "INSTALL FAIL $f"; tail -5 out/$n.inst.log | cut -c1-250; }; done
    mv b/* built/ 2>/dev/null
  else rc=1; echo "BUILD FAIL $p $(( $(date +%s)-s ))s"; tr '\r' '\n' < out/$n.log | grep -v 'Included' | tail -n 30 | cut -c1-260; fi
done
zoi list 2>/dev/null | grep -Ei 'sepol|selinux|semanage|checkpolicy|secilc|spirv|glslang|setools'
gzip -f out/*.log
exit $rc
