"""Runs in CI: unpacks each recipe's sources as Zoi does, runs its prepare(), then looks at what build() and package() ask for."""
import json,os,re,subprocess,sys,tempfile,shutil,pathlib,concurrent.futures as cf
REPO=os.getcwd(); D=json.load(open("scan.json"))
def sh(*a,**k): return subprocess.run(a,capture_output=True,text=True,errors="replace",**k)
AR=re.compile(r"\.(tar(\.\w+)?|tgz|tbz2?|txz|tzst|zip|crate)$",re.I)
B={"b_pie","b_lto","b_ndebug","b_lundef","b_sanitize","b_staticpic","b_asneeded","cpp_std","c_std","c_args","cpp_args","c_link_args","cpp_link_args","sysconfdir","localstatedir","libexecdir","sbindir","bindir","datadir","mandir","libdir","includedir","sharedstatedir","default_library","buildtype","optimization","debug","werror","warning_level","auto_features","wrap_mode","strip","unity","prefer_static","infodir","localedir","rust_std","prefix","licensedir","pkg_config_path","force_fallback_for","default_both_libraries","cpp_rtti","cpp_eh","backend","install_umask","layout","stdsplit","errorlogs"}
def one(r):
    out=[]; w=tempfile.mkdtemp(dir="/tmp",prefix="r-"); b=w+"/b"; os.mkdir(b); pd=os.path.dirname(r["recipe"])
    try:
        for s in r["sources"]:
            if s.get("path"):
                p=pathlib.Path(REPO,pd,s["path"])
                if not p.exists(): out.append("SOURCE missing in the recipe: "+s["path"]); continue
                (shutil.copytree if p.is_dir() else shutil.copy)(p,f"{b}/{s.get('name') or p.name}"); continue
            u=s.get("url"); u=[u] if isinstance(u,str) else list(u or [])
            if not u: out.append(f"SOURCE of an unknown kind: {sorted(s)}"); return r["ref"],out
            name=s.get("name") or u[0].split("?")[0].split("#")[0].rstrip("/").rsplit("/",1)[1]
            rc=1
            for x in u:
                rc=sh("curl","-sfL","--retry","3","-m","900","-o",f"{b}/{name}",x).returncode
                if rc==0: break
            if rc: out.append(f"DOWNLOAD curl {rc}: {u[0]}"); return r["ref"],out
            want={k:s[k] for k in("sha512","sha256") if s.get(k)}
            for k,v in want.items():
                h=sh(k+"sum",f"{b}/{name}").stdout.split(" ")[0]
                if h!=v: out.append(f"HASH {k} of {name} is {h[:16]}..., pinned {v[:16]}...")
            if s.get("extract",bool(AR.search(name))):
                q=sh("unzip","-qo",f"{b}/{name}","-d",b) if name.lower().endswith(".zip") else sh("tar","--no-same-owner","-xf",f"{b}/{name}","-C",b)
                if q.returncode: out.append("UNPACK "+name+": "+q.stderr[-150:].replace("\n"," / "))
        q=sh(os.environ.get("LUA","lua5.4"),f"{REPO}/recipe.lua",f"{REPO}/{r['recipe']}",b,REPO)
        lic=[]
        for l in q.stdout.split("\n"):
            if l.startswith("LICENSE\t"): lic.append(l[8:])
            elif l.startswith(("PREPARE-FAILED","ERROR")) and "\tprepare failed" not in l: out.append(l.replace("\t"," "))
        if q.returncode: out.append("LUA "+q.stderr[-200:].replace("\n"," / "))
        for l in sorted(set(lic)):
            p=l.replace("${pkgluadir}",f"{REPO}/{pd}")
            if "${" in p or p.startswith("/usr"): continue
            if any(pathlib.Path(x,p).exists() for x in (b,f"{REPO}/{pd}")): continue
            top=pathlib.Path(b,p).parent
            have=sorted({str(q.relative_to(b)) for g in ("*/*","*/LICENSES/*","*/*/*") for q in pathlib.Path(b).glob(g) if re.search(r"licen[sc]e|copying|copyright|gpl|notice",q.name,re.I) and q.is_file()})[:10]
            out.append(f"LICENSE missing: {l}; has {have}")
        f=pathlib.Path(b,".scan-build")
        for c in (f.read_text(errors="replace").split("\0")[1:] if f.exists() else []):
            e,_,s=c.partition("\1"); v=dict(re.findall(r"export (\w+)='([^']*)'",e))
            for k in ("SRC",):
                if v.get(k) and not pathlib.Path(b,v[k]).is_dir(): out.append(f"DIR {k}={v[k]} does not exist; has {sorted(x.name for x in pathlib.Path(b).iterdir() if x.is_dir())[:6]}")
            root=pathlib.Path(b,v.get("SRC",""))
            if "meson setup" in s and root.is_dir():
                if not (root/"meson.build").exists(): out.append("MESON no meson.build in "+v.get("SRC","")); continue
                o=next((root/x for x in ("meson.options","meson_options.txt") if (root/x).exists()),None)
                have=set(re.findall(r"option\s*\(\s*['\"]([\w.+-]+)",o.read_text(errors="replace"))) if o else set()
                bad=[x for x in re.findall(r"""(?<![\w-])['"]?-D([\w.:+-]+)=""",s) if ":" not in x and "." not in x and x not in B and x not in have]
                if bad: out.append(f"MESON unknown options: {sorted(set(bad))}")
            if re.search(r"(^|\s)\./configure",s) and v.get("SRC") and root.is_dir() and not (root/"configure").exists() and "auto" not in s: out.append("CONFIGURE is not in the source")
            if "cmake -S" in s and v.get("SRC") and root.is_dir() and not (root/"CMakeLists.txt").exists(): out.append("CMAKE no CMakeLists.txt in "+v["SRC"])
        return r["ref"],out
    except Exception as x: return r["ref"],out+[f"scan error {x!r}"]
    finally: sh("chmod","-R","u+rwX",w); shutil.rmtree(w,ignore_errors=True)
k,n=int(sys.argv[1]),int(sys.argv[2]); c=0
with cf.ThreadPoolExecutor(4) as ex:
    for ref,o in ex.map(one,D["recipes"][k::n]):
        c+=1
        for l in o: print("SCAN",ref,"|",l[:1300],flush=True)
print("SCAN-DONE",c)
