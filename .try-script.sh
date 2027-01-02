LIST='p:main/gengetopt p:main/hiredis p:main/distrobox p:main/cdrdao p:main/gumbo-parser p:main/ccache p:core/unbound p:main/jasper p:main/devil p:main/graphicsmagick p:main/glaze p:main/kde/vicinae p:main/litehtml p:main/mupdf p:main/appmenu-gtk-module p:main/bottom p:main/fzf p:main/glab'
set -uo pipefail
mkdir -p out; git config --system --add safe.directory '*'
zoi sync --full-history >/dev/null 2>&1 || zoi sync --full-history
REG=/var/lib/zoi/pkgs/db/zoidberg; API=https://gitlab.com/api/v4/projects/71125308/packages/generic
for x in $LIST; do r=${x#*:}; f=$r/${r##*/}.pkg.lua; install -D -m644 "$f" "$REG/$f"; done
rm -f $REG.db; zoi --offline sync >/dev/null 2>&1
sum=
for x in $LIST; do how=${x%%:*}; r=${x#*:}; f=$r/${r##*/}.pkg.lua; n=${r//\//.}; d=$PWD/built/$n; mkdir -p $d; t=$SECONDS
  [ -e "$r/lua-utils" ] || cp -r lua-utils "$r/lua-utils"
  mkdir -p pool; zoi package build "$f" --pure --pkg-dir "$PWD/pool" --overwrite=/etc/os-release --test --yes -o "$d" </dev/null >out/$n.log 2>&1; rc=$?
  echo "#### $r rc=$rc $((SECONDS-t))s"; sum="$sum $r=$rc"
  if [ $rc != 0 ]; then tail -n 45 out/$n.log | cut -c1-300; continue; fi
  sh scripts/lint-archives.sh "$f" $(find $d -name '*.zpa' ! -name '*.debug.zpa') 2>&1 | tail -n 15
  curl -s "https://gitlab.com/api/v4/projects/71125308/packages?package_name=$n&order_by=created_at&sort=desc&per_page=5" | jq -r '.[]|select(.name=="'$n'")|.version' | head -1 >old.txt; old=$(cat old.txt); nn=${r##*/}
  for a in $(find $d -name '*.zpa' ! -name '*.debug.zpa' | sort); do o="$nn-$old-linux-${a##*-linux-}"
    for s in $(tar -tf $a 2>/dev/null | grep -oE 'lib[^/]+\.so\.[0-9.]+$' | sort -u | head -8); do echo "   so $s"; done
    if curl -fsSLo old.zpa "$API/$n/$old/$o"; then zoi package abi-diff old.zpa $a 2>&1 | tail -n 12 | cut -c1-220; else echo "   no old $o"; fi
    cp "$a" pool/
  done
done
echo "SUMMARY$sum"
