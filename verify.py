"""Runs in CI: is GitHub's archive of a tag what the tag holds? Two downloads, the header's commit, the tree."""
import hashlib,os,re,subprocess,sys,time
T=[("t3code","https://github.com/pingdotgg/t3code","v0.1.17","v0.1.17",None),
   ("fluxer","https://github.com/fluxerapp/fluxer","fluxer-desktop-stable@2026.1213.22759","fluxer-desktop-stable%402026.1213.22759","c486c52f73b3b124da8f0fb2225cfbbf8554ab2d")]
GAP=int(sys.argv[1]); W=sys.argv[2]; ok=True
def run(*a,**k): return subprocess.run(a,check=True,stdout=subprocess.PIPE,**k).stdout
def say(*a): print("TAGHASH",*a,flush=True)
def check(what,good,info=""):
    global ok; ok&=bool(good); say("ok  " if good else "BAD ",what,info)
def get(url,to):
    run("curl","-sSfL","--retry","5","--retry-all-errors","-H","Cache-Control: no-cache","-o",to,url)
    h=hashlib.sha512()
    with open(to,"rb") as f:
        while b:=f.read(1<<20): h.update(b)
    return h.hexdigest()
def walk(top):
    out={}
    for d,ds,fs in os.walk(top):
        if d==top and ".git" in ds: ds.remove(".git")
        for n in fs+[x for x in ds if os.path.islink(os.path.join(d,x))]:
            p=os.path.join(d,n); r=os.path.relpath(p,top)
            if os.path.islink(p): out[r]=("link",os.readlink(p))
            else: out[r]=("x" if os.stat(p).st_mode&0o100 else "-",hashlib.sha256(open(p,"rb").read()).hexdigest())
    return out
first={}
for name,repo,tag,esc,want in T:
    d=f"{W}/{name}"; os.makedirs(d+"/tree"); url=f"{repo}/archive/refs/tags/{esc}.tar.gz"
    h=get(url,d+"/1.tar.gz"); t=time.time(); first[name]=(h,t,url,d); say(name,"sha512",h,"bytes",os.path.getsize(d+"/1.tar.gz"),time.strftime("%FT%TZ",time.gmtime(t)))
    refs=dict(reversed(l.split("\t")) for l in run("git","ls-remote",repo,f"refs/tags/{tag}",f"refs/tags/{tag}^{{}}",text=True).splitlines())
    say(name,"ls-remote",refs); commit=refs.get(f"refs/tags/{tag}^{{}}") or refs.get(f"refs/tags/{tag}")
    with open(d+"/1.tar","wb") as f: subprocess.run(["gzip","-dc",d+"/1.tar.gz"],stdout=f,check=True)
    with open(d+"/1.tar","rb") as f: head=run("git","get-tar-commit-id",stdin=f,text=True).strip()
    check(f"{name}: commit in the tar header is the tag's",head==commit and re.fullmatch("[0-9a-f]{40}",head),f"{head} {commit}")
    if want: check(f"{name}: it is the commit Flathub pins",head==want,want)
    g=d+"/clone"; run("git","init","-q",g); G=["git","-C",g]
    run(*G,"fetch","-q","--depth","1",repo,commit); run(*G,"-c","advice.detachedHead=false","checkout","-q","FETCH_HEAD")
    check(f"{name}: the clone is at that commit",run(*G,"rev-parse","HEAD",text=True).strip()==commit)
    run("tar","--no-same-owner","-xf",d+"/1.tar","-C",d+"/tree"); tops=os.listdir(d+"/tree")
    check(f"{name}: one top directory",len(tops)==1,tops)
    a,b=walk(f"{d}/tree/{tops[0]}"),walk(g); same=0; exc={}; bad=[]
    for p in sorted(a.keys()|b.keys()):
        if a.get(p)==b.get(p): same+=1; continue
        up=[p]; 
        while os.path.dirname(up[-1]): up.append(os.path.dirname(up[-1]))
        at=run(*G,"check-attr","-z","export-ignore","export-subst","--",*up,*[x+"/" for x in up[1:]],text=True).split("\0")
        s={(at[i+1],at[i]) for i in range(0,len(at)-2,3) if at[i+2]=="set"}
        why="export-ignore" if p not in a and any(k=="export-ignore" for k,_ in s) else "export-subst" if p in a and p in b and ("export-subst",p) in s else None
        if why: exc.setdefault(why,[]).append(p)
        else: bad.append((p,"only in the clone" if p not in a else "only in the archive" if p not in b else "differs"))
    say(name,"files in the archive",len(a),"in the clone",len(b),"equal",same); say(name,"excepted",{k:(len(v),v[:20]) for k,v in exc.items()})
    check(f"{name}: tree equals the clone apart from export-ignore/export-subst",a and not bad,bad[:20])
    say(name,"submodules",run(*G,"ls-files","-s",text=True).count("\n160000 "),"LFS pointers",run("bash","-c",'git -C "$1" grep -lI "^version https://git-lfs" | wc -l',"x",g,text=True).strip())
    mine=subprocess.run([*G,"archive","--format=tar",f"--prefix={tops[0]}/",commit],stdout=subprocess.PIPE,check=True).stdout
    say(name,"extra: git archive of the clone is byte for byte the same tar:",hashlib.sha256(mine).digest()==hashlib.sha256(open(d+"/1.tar","rb").read()).digest())
for name,(h,t,url,d) in first.items():
    time.sleep(max(0,t+GAP-time.time())); h2=get(url,d+"/2.tar.gz"); n=time.time()
    check(f"{name}: second download {int(n-t)} s later has the same sha512",h==h2,h2)
say("ALL-OK" if ok else "NOT OK"); sys.exit(not ok)
