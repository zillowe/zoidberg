mkdir -p out; export ZOI_NO_COLOR=1
zoi sync >/dev/null 2>&1 || zoi sync
b() { # recipe...
  for p in "$@"; do f=$(ls "core/$p"/*.pkg.lua | head -1); n=${p//\//-}; s=$SECONDS
    if zoi package build "$f" --pure --overwrite=/etc/os-release --test --yes -o "built/$n" > "out/$n.log" 2>&1; then echo "OK   $p $((SECONDS-s))s"; else echo "FAIL $p $((SECONDS-s))s"; tail -45 "out/$n.log" | cut -c1-300; fi; done; }
timeout 3400 true; b rust; ls -la built/rust
