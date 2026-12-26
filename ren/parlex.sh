# parlex.sh START: the Parlex image as it is ("image"), or updated to today's
# registry by the new Zoi ("new") or a release; then a dry run to next, and
# the update itself in a copy, with stand-in archives.
set +e; set -o pipefail; . ren/lib.sh
zoi_new; zoi sync > /dev/null 2>&1; ZO=$ZN
case $1 in image) ;; new) $ZN update --all --yes > "$OUT/first.log" 2>&1; echo "first update rc=$?"; tail -n 5 "$OUT/first.log" ;;
*) rel "$1"; $ZO --version; $ZO update --all --yes > "$OUT/first.log" 2>&1; echo "first update rc=$?"; tail -n 5 "$OUT/first.log" ;; esac
$ZN list > "$OUT/list0"; R=/w/r; mkdir -p $R/var/lib $R/etc $R/usr; cp -a /etc /usr $R/ ; cp -a /var/lib/zoi $R/var/lib/; for l in bin lib lib64 sbin; do cp -a /$l $R/ 2>/dev/null; done
# Not before the copy: Python is not in the image.
type python3 >/dev/null 2>&1 || { curl -4 -fsSL --retry 5 https://github.com/astral-sh/uv/releases/latest/download/uv-x86_64-unknown-linux-musl.tar.gz | tar -xz -C /w; UV_PYTHON_INSTALL_DIR=/w/py /w/uv-*/uv python install 3.14; ln -s "$(find /w/py -name python3.14 -path '*bin*' | head -n 1)" /w/python3; PATH=/w:$PATH; }
python3 --version
tree old main && tree new try/next-renames || exit 1
serve; rm -rf $R/var/lib/zoi/pkgs/db; use $R new "$ZN"
python3 ren/state.py $R "$OUT/before.json"
echo "== dry run"; $ZN --root $R update --all --dry-run > "$OUT/dry.log" 2>&1; echo "rc=$?"; cat "$OUT/dry.log" | cut -c1-200 | head -n 260
$ZN --root $R update --all --dry-run --plan-json > "$OUT/plan.json" 2> "$OUT/plan.err"
echo "== update"; $ZN --root $R update --all --yes > "$OUT/update.log" 2>&1; echo "rc=$?"; grep -aE 'rror|arning|cannot|same name|held' "$OUT/update.log" | cut -c1-300 | sort | uniq -c | sort -rn | head -n 40; tail -n 15 "$OUT/update.log"
python3 ren/state.py $R "$OUT/after.json"; python3 ren/check.py /w/old /w/new "$OUT/before.json" "$OUT/after.json" | grep -v '^not installed'
echo "== again"; $ZN --root $R update --all --yes 2>&1 | tail -n 15
exit 0
