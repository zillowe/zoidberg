import subprocess as S,os,re,sys,glob,lzma,urllib.request,concurrent.futures as F
from pathlib import Path
def sh(*a,**k): return S.run(a,capture_output=True,text=True,errors='replace',**k)
L=[l.rstrip('\n').split('\t') for l in open('pkgs.tsv')]; allp=sorted({p for l in L for p in l[2].split()})
C='/var/cache/pacman/pkg/'
r=sh('pacman','-S','--noconfirm','--needed','--overwrite','*',*allp); print('install all:',r.returncode,(r.stderr or '')[-1500:],flush=True)
if r.returncode:
    for l in L:
        if l[2]:
            r=sh('pacman','-S','--noconfirm','--needed','--overwrite','*',*l[2].split())
            if r.returncode: print('install',l[0],(r.stderr or r.stdout)[-300:],flush=True)
def have(p):
    o=sh('pacman','-Si',p).stdout; m=re.search(r'^Version\s*: (?:\d+:)?([^-\n]+)-(\S+)',o,re.M); a=re.search(r'^Architecture\s*: (\S+)',o,re.M); full=re.search(r'^Version\s*: (\S+)',o,re.M)
    return (m[1],full[1],a[1]) if m else (None,None,None)
def get(p,v):
    cur,full,arch=have(p)
    if cur==v or not cur:
        f=f'{C}{p}-{full}-{arch}.pkg.tar.zst'
        if cur and not os.path.exists(f): sh('pacman','-Sw','--noconfirm','-dd',p)
        if os.path.exists(f): return cur,f
    try:
        u=f'https://archive.archlinux.org/packages/{p[0]}/{p}/'; h=urllib.request.urlopen(u,timeout=60).read().decode()
        c=re.findall(r'href="([^"]+\.pkg\.tar\.zst)"',h); q=[x for x in c if re.match(re.escape(p)+r'-(?:\d+(?::|%3A))?'+re.escape(v)+r'-[\d.]+-',x)]
        if q:
            d='/w/dl/'+p+'.pkg.tar.zst'; urllib.request.urlretrieve(u+q[-1],d); return v,d
    except Exception as e: print('archive',p,e)
    f=f'{C}{p}-{full}-{arch}.pkg.tar.zst'
    if cur and not os.path.exists(f): sh('pacman','-Sw','--noconfirm','-dd',p)
    return cur,f if cur and os.path.exists(f) else None
os.makedirs('/w/dl',exist_ok=True); out=lzma.open('needed.txt.xz','wt')
for rec,v,ps in L:
    if not ps: print('\n##',rec,v,'NOT AT ARCH'); continue
    root='/w/root/'+rec.replace('/','__'); os.makedirs(root,exist_ok=True); vs=set()
    for p in ps.split():
        a,f=get(p,v); vs.add(a)
        if f: S.run(['bsdtar','-xpf',f,'-C',root],stderr=S.DEVNULL)
        else: print('no package',p)
    print('\n##',rec,v,'same' if vs=={v} else 'ARCH HAS '+str(vs),flush=True)
    for b,ds,fs in os.walk(root):
        for x in fs:
            q=os.path.join(b,x)
            if os.path.islink(q):
                out.write(f'{rec}\t{q[len(root):]}\t-> {os.readlink(q)}\n'); continue
            try: m=open(q,'rb').read(4)
            except OSError: continue
            if m!=b'\x7fELF': continue
            o=sh('readelf','-dW',q).stdout; so=re.search(r'soname: \[(.*?)\]',o); ne=re.findall(r'Shared library: \[(.*?)\]',o); rp=re.findall(r'(?:runpath|rpath): \[(.*?)\]',o)
            out.write(f"{rec}\t{q[len(root):]}\t{so[1] if so else '-'}\t{' '.join(ne)}\t{' '.join(rp)}\n")
    for s in sorted(glob.glob(f"t/{rec.replace('/','__')}/*.sh")):
        head,_,body=open(s).read().partition('#BLOCK\n'); w='/w/run/'+rec.replace('/','__'); os.makedirs(w,exist_ok=True)
        open(w+'/b.sh','w').write(body)
        open(w+'/a.sh','w').write(head+f"export ROOT={root} SRC=/w/none PKGLUADIR=/w/none HOME={w}\nset -E\ntrap 'echo \"ZF $LINENO ($?)\"' ERR\ntrap 'echo \"ZX $?\"' EXIT\n. ./b.sh\n")
        try: r=S.run(['timeout','-k','5','90','bash','a.sh'],cwd=w,stdin=S.DEVNULL,stdout=S.PIPE,stderr=S.STDOUT,text=True,errors='replace',timeout=110); t=r.stdout
        except S.TimeoutExpired as e: t='TIMEOUT'
        BL=body.split('\n'); bad=[]
        for m in re.finditer(r'^ZF (\d+) \((\d+)\)',t,re.M):
            k=int(m[1]); bad.append(f"  FAIL {os.path.basename(s)[:-3]}:{k} ({m[2]}) {BL[k-1].strip()[:200] if 0<k<=len(BL) else ''}")
        x=re.search(r'^ZX (\d+)',t,re.M)
        if bad or not x or x[1]!='0':
            print('\n'.join(dict.fromkeys(bad)) or f"  EXIT {os.path.basename(s)} {x and x[1]}")
            o=[y for y in t.split('\n') if y and not y.startswith(('ZF','ZX'))]
            for y in o[:6]: print('      |',y[:200])
    sys.stdout.flush()
    S.run(['rm','-rf',root])
out.close()
