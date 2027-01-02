mkdir -p out; export ZOI_NO_COLOR=1
zoi sync >/dev/null 2>&1 || zoi sync
b() { # recipe...
  for p in "$@"; do f=$(ls "core/$p"/*.pkg.lua | head -1); n=${p//\//-}; s=$SECONDS; t=0
    while ! zoi package build "$f" --pure --overwrite=/etc/os-release --test --yes -o "built/$n" > "out/$n.log" 2>&1; do t=$((t+1)); if [ $t -lt 3 ] && grep -q 'Text file busy' "out/$n.log"; then echo "  $p: Text file busy, again"; rm -rf "built/$n"; else t=9; break; fi; done
    if [ $t -lt 9 ]; then echo "OK   $p $((SECONDS-s))s"; else echo "FAIL $p $((SECONDS-s))s"; tail -45 "out/$n.log" | cut -c1-300; fi; done; }
b nodejs qemu; ls -la built/*
mkdir -p out/big; cp built/*/*.zpa.files out/big/
