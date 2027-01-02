set -uo pipefail
mkdir -p out; export HOME=/root
git config --system --add safe.directory '*'
zoi --version
zoi sync --full-history >/tmp/sync.log 2>&1 || tail -20 /tmp/sync.log
# the registry with the changed recipes, for what depends on them
REG=/var/lib/zoi/pkgs/db/zoidberg
for f in libnfs libetebase oath-toolkit zsh sox openxr libfbclient utfcpp libjuice libdatachannel libdisplay-info libraqm wasi/libc unicode-cldr numen kde/vicinae kde/ktextaddons matio mpage run-parts; do
  for x in $(ls main/$f/*.pkg.lua); do install -Dm644 "$x" "$REG/$x"; done
done
rm -f "$REG.db"; zoi --offline sync >/tmp/sync2.log 2>&1 || tail -20 /tmp/sync2.log
echo "overlay done"
bad=
run() { # HOW PKG
  local how=$1 p=$2 r t0=$SECONDS d; r=$(ls main/$p/*.pkg.lua); d=/tmp/o/$p; mkdir -p "$d"
  local log=out/$(echo "$p" | tr / _).log
  [ -e "main/$p/lua-utils" ] || cp -r lua-utils "main/$p/lua-utils"
  if [ "$how" = pure ]; then set -- --pure --overwrite=/etc/os-release; else set -- --method bwrap --install-deps; fi
  if timeout 3000 zoi package build "$r" "$@" --test --yes -o "$d" </dev/null >"$log" 2>&1; then echo "OK   $p $((SECONDS-t0))s"
  else echo "FAIL $p $((SECONDS-t0))s"; bad="$bad $p"; grep -v 'Included fetch' "$log" | tail -45 | cut -c1-300; fi
  sh scripts/lint-archives.sh "$r" $(find "$d" -name '*.zpa' ! -name '*.debug.zpa') 2>&1 | tail -5
}
inst() { for a in $(find "/tmp/o/$1" -name '*.zpa' ! -name '*.debug.zpa' | sort); do zoi package install "$a" --scope system --yes </dev/null >/tmp/i.log 2>&1 || { echo "install ${a##*/} failed"; tail -8 /tmp/i.log; }; done; }
for p in zsh oath-toolkit libnfs matio unicode-cldr libdisplay-info libraqm mpage run-parts kde/ktextaddons openxr sox wasi/libc libetebase libfbclient; do run pure $p; done
run pure utfcpp; inst utfcpp; run with taglib
run pure libjuice; inst libjuice; run with libdatachannel
run pure numen; inst numen; run with kde/vicinae
echo "BAD:$bad"; gzip -9 out/*.log; [ -z "$bad" ]
