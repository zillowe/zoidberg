set +e
Z=$PWD; mkdir -p out; W=$(mktemp -d); cd $W
get(){ # dir url
  mkdir -p "$1"; for i in 1 2 3; do curl -sfL --max-time 300 -o "$1/a" "$2" && break; rm -f "$1/a"; sleep 3; done
  if [ -s "$1/a" ]; then echo "GOT $1 $(stat -c %s $1/a) sha256=$(sha256sum <$1/a|cut -d' ' -f1) sha512=$(sha512sum <$1/a|cut -d' ' -f1)"; mkdir $1/s; tar -xf $1/a -C $1/s --strip-components=1 2>/dev/null || echo "no tar $1"; rm $1/a; else echo "MISSING $1 $2"; fi; }
gh=https://github.com
get cap-n $gh/capnproto/capnproto/archive/v1.6.1.tar.gz
get cro-o $gh/cronie-crond/cronie/releases/download/cronie-1.7.2/cronie-1.7.2.tar.gz
get cro-n $gh/cronie-crond/cronie/releases/download/cronie-1.8.0/cronie-1.8.0.tar.gz
get ff-o $gh/fastfetch-cli/fastfetch/archive/refs/tags/2.72.0.tar.gz
get ff-n $gh/fastfetch-cli/fastfetch/archive/refs/tags/2.74.0.tar.gz
get clp-o $gh/coin-or/Clp/archive/releases/1.17.11.tar.gz
get clp-n $gh/coin-or/Clp/archive/releases/1.17.12.tar.gz
get bv-o https://codeberg.org/wvhulle/bootvine/archive/v0.5.0.tar.gz
get bv-n https://codeberg.org/wvhulle/bootvine/archive/v0.6.0.tar.gz
get dbx $gh/89luca89/distrobox/archive/refs/tags/2.0.1.tar.gz
get cdr https://downloads.sourceforge.net/cdrdao/cdrdao-1.3.0.tar.bz2
get cdr-o https://downloads.sourceforge.net/cdrdao/cdrdao-1.2.6.tar.bz2
get cdr-tag $gh/cdrdao/cdrdao/archive/refs/tags/rel_1_3_0.tar.gz
get pb $gh/protocolbuffers/protobuf/archive/v37.1/protobuf-v37.1.tar.gz
get pbraw $gh/protocolbuffers/protobuf/archive/refs/tags/v37.1.tar.gz
get disc $gh/Orc/discount/archive/v3.0.2.0.tar.gz
get disc-o $gh/Orc/discount/archive/v3.0.0d.tar.gz
get jxr-o $gh/mircomir/jxrlib/archive/1.4.10/jxrlib-1.4.10.tar.gz
get jxr-o9 $gh/mircomir/jxrlib/archive/1.4.9/jxrlib-1.4.9.tar.gz
get jxr-n $gh/mircomir/jxrlib/archive/1.5.0/jxrlib-1.5.0.tar.gz
get boost https://archives.boost.io/release/1.93.0/source/boost_1_93_0.tar.bz2
P=$Z/main
rev(){ for p in "$2"/*.patch; do patch -d $1/s -Rp1 --dry-run -f -i "$p" >/tmp/o 2>&1 && echo "UPSTREAM $1 $(basename $p)" || { echo "NOT-REVERSIBLE $1 $(basename $p)"; tail -12 /tmp/o; }; patch -d $1/s -p1 --dry-run -f -i "$p" >/tmp/o 2>&1 && echo "APPLIES $1 $(basename $p)" || { echo "FAILS $1 $(basename $p)"; cat /tmp/o|tail -14; }; done; }
rev cap-n $P/capnproto/patches; rev cro-n $P/cronie/patches; rev ff-n $P/fastfetch/patches; rev clp-n $P/coin-or/clp/patches; rev bv-n $P/bootvine/patches; rev boost $P/boost/patches
sed -n 1,30p clp-n/s/Clp/src/ClpCholeskyUfl.cpp
d(){ diff -ruN "$@" ; }
d cro-o/s cro-n/s -x configure -x Makefile.in -x aclocal.m4 -x 'config.*' -x 'test-driver' -x compile -x missing -x depcomp -x install-sh > $Z/out/cronie.diff
(d ff-o/s/CMakeLists.txt ff-n/s/CMakeLists.txt; d ff-o/s/src/detection/packages ff-n/s/src/detection/packages; d ff-o/s/src/modules/packages ff-n/s/src/modules/packages) > $Z/out/ff.diff
diff <(grep -n sorcery -A3 -B3 ff-o/s/doc/json_schema.json) <(grep -n sorcery -A3 -B3 ff-n/s/doc/json_schema.json) > $Z/out/ff-schema.diff
mkdir -p $Z/out/ffsrc; (cd ff-n/s; cp --parents src/detection/packages/packages{.h,_linux.c,_apple.c,_nix.c} src/modules/packages/* CMakeLists.txt doc/json_schema.json CHANGELOG.md $Z/out/ffsrc/)
d clp-o/s clp-n/s -x configure -x '*.m4' > $Z/out/clp.diff
d bv-o/s bv-n/s -x Cargo.lock > $Z/out/bootvine.diff; tar -czf $Z/out/bootvine-n.tgz -C bv-n/s .
mkdir $Z/out/dbx; (cd dbx/s; find . -type f | sort > $Z/out/dbx/files.txt; cp --parents go.mod Makefile install* uninstall* .goreleaser* README.md CHANGELOG* $Z/out/dbx/ 2>/dev/null; ls -la)
d cdr-o/s cdr/s -x configure -x '*.in' -x aclocal.m4 > $Z/out/cdrdao.diff; cp cdr/s/configure.ac cdr/s/NEWS cdr/s/README* $Z/out/ 2>/dev/null
d disc-o/s disc/s > $Z/out/discount.diff
d jxr-o9/s jxr-o/s > $Z/out/jxr-4.10.diff; d jxr-o/s jxr-n/s > $Z/out/jxr-5.diff
# firefox: Mozilla's sums and signature
curl -sfL https://archive.mozilla.org/pub/firefox/releases/162.0.2/SHA512SUMS | grep 'source/firefox-162.0.2.source.tar.xz$'
curl -sL --max-time 60 -o /dev/null -w '%{http_code} %{size_download}\n' https://www.openprinting.org/download/foomatic/foomatic-db-4.0-20260511.tar.gz
ls -la $Z/out; gzip $Z/out/*.diff
