mkdir -p out; export ZOI_NO_COLOR=1
zoi sync >/dev/null 2>&1 || zoi sync
b() { # recipe...
  for p in "$@"; do f=$(ls "core/$p"/*.pkg.lua | head -1); n=${p//\//-}; s=$SECONDS; t=0
    while ! zoi package build "$f" --pure --overwrite=/etc/os-release --test --yes -o "built/$n" > "out/$n.log" 2>&1; do t=$((t+1)); if [ $t -lt 3 ] && grep -q 'Text file busy' "out/$n.log"; then echo "  $p: Text file busy, again"; rm -rf "built/$n"; else t=9; break; fi; done
    if [ $t -lt 9 ]; then echo "OK   $p $((SECONDS-s))s"; else echo "FAIL $p $((SECONDS-s))s"; tail -45 "out/$n.log" | cut -c1-300; fi; done; }
REG=/var/lib/zoi/pkgs/db/zoidberg
prep() { # the registry as after this update, for `with` builds
  git config --system --add safe.directory '*'; zoi sync --full-history >/dev/null 2>&1 || true
  for f in $(ls core/{spirv-headers,spirv-tools,glslang,shaderc,vulkan-headers,vulkan-icd-loader}/*.pkg.lua); do install -D -m644 "$f" "$REG/$f"; done
  rm -f $REG.db; zoi --offline sync >/dev/null 2>&1 || true; }
w() { # recipe...: builds with this container's (new) packages, then installs the result
  for p in "$@"; do f=$(ls "core/$p"/*.pkg.lua | head -1); n=${p//\//-}; s=$SECONDS
    [ -e "core/$p/lua-utils" ] || cp -r lua-utils "core/$p/lua-utils"
    if zoi package build "$f" --method bwrap --install-deps --test --yes -o "built/$n" > "out/$n.log" 2>&1 </dev/null; then echo "OK   $p $((SECONDS-s))s"
      for a in $(find "built/$n" -name '*.zpa' ! -name '*.debug.zpa' | sort); do zoi package install "$a" --scope system --yes </dev/null >/dev/null 2>&1 || echo "  install failed: $a"; done
    else echo "FAIL $p $((SECONDS-s))s"; tail -45 "out/$n.log" | cut -c1-300; fi; done; }
abi() {
	local recipe=$1 dir=$2 json name id old archive file
	json=$(zoi package inspect "$recipe" --json)
	name=$(jq -r .name <<<"$json")
	id=$(jq -r '(.repo | gsub("/"; ".")) + "." + .name' <<<"$json")
	old=$(git show "$BASE:$recipe" >"$OUT/old.pkg.lua" \
		&& sed -n 's/.*ZOI\.VERSION or "\([^"]*\)".*/\1/p' "$OUT/old.pkg.lua" | head -n 1)
	old="$old-$(sed -n 's/^[[:space:]]*revision = "\([0-9]*\)".*/\1/p' "$OUT/old.pkg.lua" | head -n 1)"
	for archive in "$dir/$name"-*.zpa; do
		case "$archive" in *.debug.zpa) continue ;; esac
		# name-VERSION-REVISION-linux-amd64[.sub].zpa
		file="$name-$old-linux-${archive##*-linux-}"
		if curl -fsSL -o "$OUT/old.zpa" "https://gitlab.com/api/v4/projects/71125308/packages/generic/$id/$old/$file"; then
			zoi package abi-diff "$OUT/old.zpa" "$archive" \
				|| echo "^ Rebuild what uses these: bump the revision of its recipe after this one is published."
		else
			echo "No published $file to compare with."
		fi
	done
}
OUT=$(mktemp -d); git fetch -q --depth 1 origin main && BASE=$(git rev-parse FETCH_HEAD)
ab() { for p in "$@"; do f=$(ls "core/$p"/*.pkg.lua | head -1); n=${p//\//-}; [ -d "built/$n" ] || continue; echo "== abi $p"; abi "$f" "built/$n" > "out/$n.abi" 2>&1 || echo "  abi-diff: exit $?"; head -40 "out/$n.abi" | cut -c1-200; done; }
n() { # recipe...: native build with this container's packages, then installs the result
  for p in "$@"; do f=$(ls "core/$p"/*.pkg.lua | head -1); n=${p//\//-}; s=$SECONDS
    deps=$(grep -oE '"zoi:@[^" ]+"' "$f" | tr -d '"' | sed 's/^zoi://' | grep -vE '@core/(spirv-headers|spirv-tools|glslang|shaderc|vulkan-headers|vulkan-icd-loader)$' | sort -u)
    for d in $deps; do for t in 1 2 3; do zoi install "$d" --scope system --yes --keep-siblings </dev/null > out/$n.deps.log 2>&1 && break; done || { echo "  dep $d failed"; tail -3 out/$n.deps.log; }; done
    if zoi package build "$f" --method native --test --yes -o "built/$n" > "out/$n.log" 2>&1 </dev/null; then echo "OK   $p $((SECONDS-s))s"
      for a in $(find "built/$n" -name '*.zpa' ! -name '*.debug.zpa' | sort); do zoi package install "$a" --scope system --yes </dev/null > out/$n.inst 2>&1 || { echo "  install failed: $a"; tail -3 out/$n.inst; }; done
    else echo "FAIL $p $((SECONDS-s))s"; tail -30 "out/$n.log" | cut -c1-250; fi; done; }
b rsync xorg/xorgproto
grep -nE '^(FAIL|ERROR) ' out/rsync.log; for t in $(grep -oE '^(FAIL|ERROR) +[^ ]+' out/rsync.log | awk '{print $2}' | sort -u); do sed -n "/^----- $t log follows/,/^----- $t .*ends/p" out/rsync.log | head -40 | cut -c1-250; done
n spirv-headers spirv-tools glslang shaderc vulkan-headers vulkan-icd-loader
ab spirv-tools shaderc vulkan-icd-loader
b vim qemu
