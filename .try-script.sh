set -uo pipefail
mkdir -p out; export HOME=/root
git config --system --add safe.directory '*'
zoi --version
zoi sync --full-history >/tmp/sync.log 2>&1 || zoi sync --full-history 2>&1 | tail -5
zoi install @core/python --scope system --yes </dev/null >out/py.log 2>&1; command -v python3 || { tail -20 out/py.log; exit 1; }
REG=/var/lib/zoi/pkgs/db/zoidberg; API=https://gitlab.com/api/v4/projects/71125308/packages/generic
for f in spirv-llvm-translator zsh libfbclient renderdoc utfcpp libjuice libdatachannel numen kde/vicinae libplist libimobiledevice-glue libtatsu volk vulkan-tools; do for x in $(ls main/$f/*.pkg.lua); do install -Dm644 "$x" "$REG/$x"; done; done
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
rm -f $REG.db; zoi --offline sync >/tmp/sync2.log 2>&1 || tail -20 /tmp/sync2.log
echo "overlay done"
bad=
run() { # HOW PKG (HOW is ignored: all are pure)
  local p=$2 r t0=$SECONDS d; r=$(ls main/$p/*.pkg.lua); d=/tmp/o/$p; mkdir -p "$d"
  local log=out/$(echo "$p" | tr / _).log
  [ -e "main/$p/lua-utils" ] || cp -r lua-utils "main/$p/lua-utils"
  if timeout 3000 zoi package build "$r" --pure --overwrite=/etc/os-release --no-zsa --sign /tmp/k/trial.secret.asc --test --yes -o "$d" </dev/null >"$log" 2>&1; then echo "OK   $p $((SECONDS-t0))s"
  else echo "FAIL $p $((SECONDS-t0))s"; bad="$bad $p"; grep -v 'Included fetch\|verified: \|Using cached\|^Installing\|^Archive size\|^Downloaded' "$log" | grep -v 'insecure HTTP' | tail -60 | cut -c1-300; return; fi
  sh scripts/lint-archives.sh "$r" $(find "$d" -name '*.zpa' ! -name '*.debug.zpa') 2>&1 | tail -5 | cut -c1-250
  for a in $(find "$d" -name '*.zpa' ! -name '*.debug.zpa'); do tar -tf "$a" 2>/dev/null | grep -oE 'lib[^/]+\.so\.[0-9.]+$' | sort -u | head -4 | sed 's/^/   so /'; done | sort -u | head -8
}
inst() { local p=$1 id a v n; id=main.${p//\//.}; n=${p##*/}; a=$(find /tmp/o/$p -name '*.zpa' ! -name '*.debug.zpa' | sort | head -1); [ -n "$a" ] || return
  v=${a##*/}; v=${v#$n-}; v=${v%%-linux-*}; mkdir -p /tmp/mirror/$id/$v; cp /tmp/o/$p/*.zpa /tmp/mirror/$id/$v/; }
run pure zsh; run pure libfbclient; run pure renderdoc
run pure utfcpp; inst utfcpp; run with taglib
run pure libjuice; inst libjuice; run with libdatachannel
run pure libplist; inst libplist; run with libimobiledevice-glue; inst libimobiledevice-glue; run with libtatsu
run pure volk; inst volk; run with vulkan-tools
run pure numen; inst numen; run with kde/vicinae
echo "BAD:$bad"; gzip -9 out/*.log; [ -z "$bad" ]
