# standin.sh OLDREF WITH: every renamed package installed from OLDREF by the
# Zoi WITH ("new" or a release), then updated to next by the new one.
set +e; set -o pipefail; . ren/lib.sh
zoi_new; ZO=$ZN; [ "$2" = new ] || rel "$2"; $ZO --version
tree old "$1" && tree new try/next-renames || exit 1
serve; R=/w/r; mkdir -p $R/etc; printf 'ID=parlex\nID_LIKE=zoios\nNAME=Parlex\n' > $R/etc/os-release; use $R old "$ZO"
python3 ren/pick.py /w/old /w/new > "$OUT/pick" 2> "$OUT/pick.err"; cat "$OUT/pick.err"
inst() { timeout 900 "$ZO" --root $R install --scope system --yes "$@" >> "$OUT/install.log" 2>&1; }
some() { inst "$@" && return; [ $# = 1 ] && { echo "NOT INSTALLED $1: $(grep -aiE 'error|conflict|cannot' "$OUT/install.log" | tail -n 2 | cut -c1-300 | tr '\n' ' ')"; return; }; local h=$(($# / 2)); some "${@:1:h}"; some "${@:h+1}"; }
echo "== install: dependents first"; date
some $(awk '$1=="DEPENDENT"{print $2}' "$OUT/pick"); python3 ren/state.py $R "$OUT/s1.json"; date
some $(python3 - "$OUT/pick" "$OUT/s1.json" <<'P'
import json,sys
have=json.load(open(sys.argv[2]))
print(*[l.split()[1] for l in open(sys.argv[1]) if l.startswith("OLD") and l.split()[1] not in have and l.split()[1]+":main" not in have])
P
)
date; python3 ren/state.py $R "$OUT/before.json"
[ "$2" = new ] && cp -a $R /w/p
# Those that conflict with others above have a root of their own.
R1=$R; R=/w/q; mkdir -p $R/etc; cp $R1/etc/os-release $R/etc/; use $R old "$ZO"
some @main/parlex-desktop:plasma @main/kde/plasma-pa @main/kde/plasma-bigscreen; some @main/networkmanager-strongswan @main/networkmanager-strongswan:gnome; some @main/parlex-desktop
python3 ren/state.py $R "$OUT/q0.json"; use $R new "$ZN"
"$ZN" --root $R update --all --yes > "$OUT/q.log" 2>&1; echo "second root rc=$?"; tail -n 6 "$OUT/q.log"
python3 ren/state.py $R "$OUT/q1.json"; python3 ren/check.py /w/old /w/new "$OUT/q0.json" "$OUT/q1.json" | grep -v '^not installed'; R=$R1
use $R new "$ZN"
echo "== dry run"; "$ZN" --root $R update --all --dry-run > "$OUT/dry.log" 2>&1; echo "rc=$?"; grep -aE 'rror|roblem|cannot|same name' "$OUT/dry.log" | head -n 40; tail -n 15 "$OUT/dry.log"
"$ZN" --root $R update --all --dry-run --plan-json > "$OUT/plan.json" 2> "$OUT/plan.err"
echo "== update"; date; "$ZN" --root $R update --all --yes > "$OUT/update.log" 2>&1; echo "rc=$?"; date; grep -aE 'rror|arning|cannot|same name|held' "$OUT/update.log" | sort | uniq -c | sort -rn | head -n 60; tail -n 15 "$OUT/update.log"
python3 ren/state.py $R "$OUT/after.json"; python3 ren/check.py /w/old /w/new "$OUT/before.json" "$OUT/after.json"; echo "archives of one name refused: $(cat "$OUT"/*.log | grep -ac 'archives of the same name')"
echo "== again"; "$ZN" --root $R update --all --yes 2>&1 | tail -n 15; "$ZN" --root $R autoremove --dry-run 2>&1 | tail -n 15; "$ZN" --root $R doctor 2>&1 | tail -n 40
[ -d /w/p ] || exit 0
echo; echo "== with pins"; R=/w/p
P="$(python3 - "$OUT/before.json" /w/new <<'P'
import json,sys,tree
b=json.load(open(sys.argv[1])); r=tree.renames(sys.argv[2])
k=[x for x in r if x in b]
s=[x for x in k if r[x][0][1] is None and tree.load(sys.argv[2])[r[x][0][0]]["subs"]]; w=[x for x in k if x not in s]
print(*(s[:3]+w[:2]+[x for x in w if b[x]["reason"]!="direct"][:1]))
P
)"
for p in $P; do "$ZN" --root $R pin "$p" 2>&1 | tail -n 2; done; "$ZN" --root $R pin list; find $R -name pinned.json -exec cat {} +
use $R new "$ZN"
"$ZN" --root $R update --all --yes > "$OUT/pinned.log" 2>&1; echo "rc=$?"; grep -aE 'pin|rror' "$OUT/pinned.log" | cut -c1-300 | head -n 40; tail -n 15 "$OUT/pinned.log"
python3 ren/state.py $R "$OUT/pinned.json"; python3 ren/check.py /w/old /w/new "$OUT/before.json" "$OUT/pinned.json" $P
for p in $P; do "$ZN" --root $R unpin "$p" 2>&1 | tail -n 1; done
"$ZN" --root $R update --all --yes > "$OUT/unpinned.log" 2>&1; echo "after unpin rc=$?"; tail -n 8 "$OUT/unpinned.log"
python3 ren/state.py $R "$OUT/unpinned.json"; python3 ren/check.py /w/old /w/new "$OUT/before.json" "$OUT/unpinned.json" | grep -v '^not installed'
exit 0
