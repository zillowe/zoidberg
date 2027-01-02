mkdir -p out; export ZOI_NO_COLOR=1
zoi sync >/dev/null 2>&1 || zoi sync
b() { # recipe...
  for p in "$@"; do f=$(ls "core/$p"/*.pkg.lua | head -1); n=${p//\//-}; s=$SECONDS
    if zoi package build "$f" --pure --overwrite=/etc/os-release --test --yes -o "built/$n" > "out/$n.log" 2>&1; then echo "OK   $p $((SECONDS-s))s"; else echo "FAIL $p $((SECONDS-s))s"; tail -45 "out/$n.log" | cut -c1-300; fi; done; }
curl -fsSL https://downloads.sourceforge.net/project/tcl/Tcl/9.1.0/tk9.1.0-src.tar.gz | sha1sum
curl -fsSL "https://sourceforge.net/projects/tcl/files/Tcl/9.1.0/" | grep -o '"tk9.1.0-src.tar.gz":{[^}]*}' | head -c 800; echo
b meson rsync mokutil netpbm parallel uasm shadow tk lz4 openssh policycoreutils secilc pcsclite xmlsec umockdev networkmanager/strongswan libxkbcommon mtr nano
for n in shadow tk lz4 openssh xmlsec; do echo "== $n"; ls -la built/$n; done
ls built/*/ | head -60
