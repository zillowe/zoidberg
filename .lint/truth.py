"""The trial's archives looked at with readelf instead of Zoi, to compare with lint. Runs in CI: truth.py PLAN.tsv WORKDIR"""
import collections, hashlib, json, pathlib, re, subprocess, sys, urllib.request
API = "https://gitlab.com/api/v4/projects/71125308/packages/generic/"
FORT = set("memcpy memmove memset strcpy stpcpy strcat strncpy strncat sprintf snprintf vsprintf vsnprintf printf fprintf read pread fgets realpath getcwd wcscpy".split())
for n, line in enumerate(open(sys.argv[1])):
    _, group, name, sub, url, sha, *_ = line.rstrip("\n").split("\t")
    d = pathlib.Path(sys.argv[2]) / str(n); d.mkdir(parents=True)
    z = d.with_suffix(".zpa")
    z.write_bytes(urllib.request.urlopen(API + url).read())
    assert hashlib.sha512(z.read_bytes()).hexdigest() == sha
    subprocess.run(f"zstd -dqc {z} | tar --no-same-owner -xf - -C {d}", shell=True, check=True)
    m = json.load(open(d / "manifest.json"))
    c = collections.Counter(); odd = []; lic = set(); seen = set()
    for key, mapping in m["mappings"].items():
        for scope in mapping["scopes"].values():
            for x in scope.get("dirs") or []:
                c["dirs"] += 1
                if x.get("mode", 0) & 0o6002: odd.append(f"DIR {x['mode'] & 0o7777:o} {x['path']}")
            for f in scope.get("files") or []:
                t = f["dest"].replace("${usrroot}", "")
                if t in seen: continue
                seen.add(t); c["files"] += 1; mode = f["mode"] & 0o7777
                if mode & 0o6022 or f.get("owner", "root") != "root" or f.get("group", "root") != "root": odd.append(f"FILE {mode:o} {f.get('owner')}:{f.get('group')} {t}")
                if "licen" in t.lower() or "copying" in t.lower(): lic.add(t)
                p = d / "pool" / f["hash"]
                if open(p, "rb").read(4) != b"\x7fELF": continue
                o = subprocess.run(["readelf", "-hldSW", "--dyn-syms", str(p)], capture_output=True, text=True).stdout
                kind = re.search(r"Type:\s+(\w+)", o)[1]; c["elf"] += 1; c[kind] += 1
                dyn = "Dynamic section at" in o
                imports = {s.split("@")[0] for s in re.findall(r" UND (\S+)", o)}
                chk = {s for s in imports if s.endswith("_chk")}
                what = []
                if kind != "REL":
                    if kind == "EXEC": what.append("no PIE")
                    if dyn and "GNU_RELRO" not in o: what.append("no RELRO")
                    if dyn and not re.search(r"BIND_NOW|FLAGS_1.*\bNOW\b", o): what.append("lazy")
                    if not re.search(r"GNU_STACK", o): what.append("NO GNU_STACK header")
                    elif re.search(r"GNU_STACK.*RWE", o): what.append("EXECSTACK")
                    if "(TEXTREL)" in o: what.append("TEXTREL")
                for r in re.findall(r"\((?:RPATH|RUNPATH)\).*\[(.*)\]", o): what.append("RPATH " + r)
                if ".debug_info" in o: what.append("debug info")
                elif " .symtab" in o and kind != "REL": what.append("symtab")
                c["canary"] += "__stack_chk_fail" in imports; c["fortified"] += bool(chk)
                if not chk and imports & FORT: what.append("unfortified calls: " + " ".join(sorted(imports & FORT)))
                if what: odd.append(f"ELF {t}: {'; '.join(what)}")
    print(f"=== {name}:{sub} {dict(c)} licences {len(lic)} {sorted(lic)[:2]}"); print(*("  " + x for x in odd), sep="\n", flush=True)
