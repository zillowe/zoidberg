# Sourced by the jobs. ZN: the new Zoi.
G=https://gitlab.com/zillowe/zillwen/zusty/zoidberg.git
OUT=$CI_PROJECT_DIR/out; mkdir -p "$OUT" /w
export PYTHONPATH=$CI_PROJECT_DIR/ren PYTHONDONTWRITEBYTECODE=1
zoi_new() { curl -4 -fsSL --retry 5 "https://gitlab.com/zillowe/zillwen/zusty/zoi/-/jobs/$BUILD/artifacts/raw/scripts/release/zoi-linux-amd64" -o /w/zoi-new; chmod +x /w/zoi-new; ZN=/w/zoi-new; $ZN --version; }
rel() { curl -4 -fsSL --retry 5 "https://gitlab.com/zillowe/zillwen/zusty/zoi/-/releases/Prod-Release-$1/downloads/zoi-linux-amd64.tar.zst" -o /w/z.tar.zst; mkdir -p "/w/z$1"; tar -xf /w/z.tar.zst -C "/w/z$1"; ZO=$(find "/w/z$1" -type f -name zoi | head -n 1); }
# tree NAME REF: the registry at REF in /w/NAME, with stand-in archives
tree() {
  git init -q "/w/$1"; git -C "/w/$1" fetch -q --depth 1 "$G" "$2" && git -C "/w/$1" checkout -q FETCH_HEAD || return 1
  echo "$1: $2 $(git -C "/w/$1" log -1 --format='%h %s')"
  rm -rf "/w/$1/index" "/w/$1/.git" "/w/$1/scripts"
  local u="http://127.0.0.1:8099/$1/{repo}/{name}/{full_version}/{name}-{full_version}-{platform}.zpa"
  printf 'name: Zoidberg\ndescription: test\nhandle: zoidberg\npkg:\n  - type: main\n    url: "%s"\n    hash: "%s.hash"\nrepos:\n' "$u" "$u" > "/w/$1/repo.yaml"
  for r in core main extra zillowe; do printf '  - name: %s\n    type: official\n    active: true\n' $r; done >> "/w/$1/repo.yaml"
}
serve() { python3 ren/serve.py 8099 old=/w/old new=/w/new > "$OUT/server.log" 2>&1 & sleep 2; curl -s -o /dev/null -w 'server: %{http_code}\n' "http://127.0.0.1:8099/x"; }
# use ROOT NAME ZOI: ROOT's registry is /w/NAME from now on
use() {
  local d
  for d in "$1/etc/zoi" "$1/root/.zoi/pkgs" "$1/root/.config/zoi"; do mkdir -p "$d"; printf 'default_registry:\n  handle: zoidberg\n  url: /w/%s\n' "$2" > "$d/config.yaml"; done
  "$3" --root "$1" sync --force > "$OUT/sync-$2.log" 2>&1; echo "sync $2: rc=$?"; tail -n 3 "$OUT/sync-$2.log"
}
