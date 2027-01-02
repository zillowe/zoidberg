LIST='core/python/mypy-extensions main/python/scikit-build-core core/python/python-sbom core/python/hypothesis main/python/railroad-diagrams core/python/docutils core/python/pygments core/python/librt core/python/mypy core/python/argon2-cffi-bindings core/python/python-sbom-backend core/python/platformdirs core/python/attrs main/python/pyparsing core/python/sphinx-rtd-theme core/python/myst-parser main/python/pydata-sphinx-theme core/python/markdown core/python/stevedore core/python/rpds-py core/python/werkzeug main/python/argcomplete main/python/chardet main/python/soupsieve main/python/wcwidth main/python/protobuf main/python/sip main/python/pyqt-builder main/python/pyqt5-sip main/python/pyqt6-sip main/python/pyqt5'
set -uo pipefail
mkdir -p out built; git config --system --add safe.directory '*'
zoi sync --full-history >/dev/null 2>&1 || zoi sync --full-history | tail -5
zoi install @core/python --scope system --yes </dev/null >out/py.log 2>&1; command -v python3 || { tail -20 out/py.log; exit 1; }
REG=/var/lib/zoi/pkgs/db/zoidberg; API=https://gitlab.com/api/v4/projects/71125308/packages/generic
eval "${PRE:-}"
for x in $LIST ${WITH:-}; do f=$x/${x##*/}.pkg.lua; install -D -m644 "$f" "$REG/$f"; done
# A mirror on this machine: archives built here, else a redirect to the registry.
mkdir -p /tmp/mirror; cat > /tmp/mirror.py <<'P'
import http.server,os,hashlib
ROOT='/tmp/mirror'; API=os.environ['API']
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(s,body=True):
        p=os.path.normpath(s.path.lstrip('/')); f=os.path.join(ROOT,p); data=None
        if os.path.isfile(f): data=open(f,'rb').read()
        elif p.endswith('.hash') and os.path.isfile(f[:-5]): data=hashlib.sha512(open(f[:-5],'rb').read()).hexdigest().encode()+b'  '+os.path.basename(f[:-5]).encode()+b'\n'
        elif os.path.isdir(os.path.dirname(f)): s.send_error(404); return
        if data is None: s.send_response(302); s.send_header('Location',API+'/'+p); s.send_header('Content-Length','0'); s.end_headers(); return
        s.send_response(200); s.send_header('Content-Length',str(len(data))); s.end_headers()
        if body: s.wfile.write(data)
    def do_HEAD(s): s.do_GET(False)
    def log_message(s,*a): pass
http.server.ThreadingHTTPServer(('127.0.0.1',8099),H).serve_forever()
P
API=$API python3 -I /tmp/mirror.py & sleep 2
curl -fsSL http://127.0.0.1:8099/main.python.proton-core/0.7.0-1/proton-core-0.7.0-1-linux-amd64.zpa.hash || exit 1
sed -i "s|$API/|http://127.0.0.1:8099/|" $REG/repo.yaml
zoi pgp generate --no-passphrase --yes --output /tmp/k --name trial 'Trial <trial@example.org>' >out/key.log 2>&1; ls /tmp/k
zoi pgp add --path /tmp/k/trial.asc --name trial --yes >>out/key.log 2>&1 || { cat out/key.log; ls /tmp/k; }
cat /etc/zoi/config.yaml >out/config.before 2>&1
python3 - <<'P'
import re,os
p='/etc/zoi/config.yaml'; t=open(p).read() if os.path.exists(p) else ''
if re.search(r'^default_registry:',t,re.M):
    if re.search(r'^  authorities:',t,re.M): t=re.sub(r'^  authorities:.*\n',lambda m:m.group(0).replace('[]','')+'    - trial\n',t,count=1,flags=re.M)
    else: t=re.sub(r'^default_registry:[^\n]*\n','default_registry:\n  authorities:\n    - trial\n',t,count=1,flags=re.M)
else: t+='\ndefault_registry:\n  handle: zoidberg\n  url: https://gitlab.com/zillowe/zillwen/zusty/zoidberg.git\n  authorities:\n    - trial\n'
open(p,'w').write(t)
P
cat /etc/zoi/config.yaml >out/config.after
# a --pure root has its own configuration and keyring: give it the trial key
(while :; do for d in /var/tmp/zoi-pure-*/; do [ -d "$d" ] && [ ! -e "$d/etc/zoi/config.yaml" ] && { mkdir -p "$d/etc/zoi" "$d/var/lib/zoi/pgps" && cp -n /var/lib/zoi/pgps/* "$d/var/lib/zoi/pgps/" && cp /etc/zoi/config.yaml "$d/etc/zoi/config.yaml"; } 2>/dev/null; done; sleep 0.03; done) &
ls -la /var/lib/zoi/pgps
rm -f $REG.db; zoi --offline sync >out/sync.log 2>&1; tail -3 out/sync.log
sum=
for r in $LIST; do f=$r/${r##*/}.pkg.lua; n=${r//\//.}; nn=${r##*/}; d=$PWD/built/$n; mkdir -p $d; t=$SECONDS
  [ -e "$r/lua-utils" ] || cp -r lua-utils "$r/lua-utils"
  timeout ${LIMIT:-2400} zoi package build "$f" --pure --overwrite=/etc/os-release --test --yes --no-zsa --sign /tmp/k/trial.secret.asc -o "$d" </dev/null >out/$n.log 2>&1; rc=$?
  echo "#### $r rc=$rc $((SECONDS-t))s"; sum="$sum $r=$rc"
  if [ $rc != 0 ]; then tail -n ${TAIL:-50} out/$n.log | cut -c1-300; continue; fi
  sh scripts/lint-archives.sh "$f" $(find $d -name '*.zpa' ! -name '*.debug.zpa') 2>&1 | tail -n 12 | cut -c1-250
  a=$(find $d -name '*.zpa' ! -name '*.debug.zpa' | sort | head -1); v=$(basename $a); v=${v#$nn-}; v=${v%%-linux-*}
  mkdir -p /tmp/mirror/$n/$v; cp $d/*.zpa /tmp/mirror/$n/$v/
  old=$(curl -s "https://gitlab.com/api/v4/projects/71125308/packages?package_name=$n&order_by=created_at&sort=desc&per_page=5" | jq -r '.[]|select(.name=="'$n'")|.version' | head -1)
  for a in $(find $d -name '*.zpa' ! -name '*.debug.zpa' | sort); do o="$nn-$old-linux-${a##*-linux-}"
    if curl -fsSLo old.zpa "$API/$n/$old/$o"; then zoi package abi-diff old.zpa $a 2>&1 | tail -n 8 | cut -c1-220; zoi package list old.zpa >o.l 2>/dev/null; else echo "   no old $o"; fi
  done
done
echo "SUMMARY$sum"
