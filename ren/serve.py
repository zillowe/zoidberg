"""Serves a stand-in archive for every recipe of a tree:
  serve.py PORT NAME=TREE...
/NAME/<repo>/<package>/<full version>/<file>.zpa[.hash]
Its files are one named like the package, and those of the packages it
replaces, so that two of them side by side are a file conflict."""
import functools, hashlib, io, json, os, sys, tarfile
from compression import zstd
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import tree

WHOLES = json.load(open(os.environ["WHOLES"])) if os.environ.get("WHOLES") else {}
TREES = dict(a.split("=", 1) for a in sys.argv[2:])


def slot(pkg, sub):
    return pkg[1:].replace("/", "_") + ("." + sub if sub else "")


@functools.lru_cache(None)
def archive(name, pkg, version, file):
    r = tree.load(TREES[name]).get(pkg)
    base = pkg.rsplit("/", 1)[1]
    if r is None or not file.startswith(f"{base}-{version}-linux-amd64"):
        return None
    sub = file[len(f"{base}-{version}-linux-amd64"):-len(".zpa")].lstrip(".")
    names = [slot(pkg, sub)]
    main = r["subs"][0] if r["subs"] else ""
    if sub in ("main", main, ""):
        named = {o for v in r["sub_replaces"].values() for o in v}
        names += [slot(o, "") for o in r["replaces"] if o not in named and ":" not in o]
    names += [slot(o, "") for o in r["sub_replaces"].get(sub, ()) if ":" not in o]
    if sub:
        # A split package under a new name: its parts have what they had.
        named = {o for v in r["sub_replaces"].values() for o in v}
        names += [slot(o, sub) for o in r["replaces"] if o not in named and ":" not in o]
    if name == "old" and pkg in WHOLES:
        # In one piece it has the files of all its parts, and one of its own.
        names += [slot(pkg, s) for s in WHOLES[pkg]] + [slot(pkg, "gone")]
    pool, files, data = {}, [], {}
    for n in dict.fromkeys(names):
        body = f"{n} of {pkg} {version} {sub}\n".encode()
        h = "sha512-" + hashlib.sha512(body).hexdigest()
        pool[h] = {"size": len(body)}
        data[h] = body
        files.append({"dest": "${usrroot}/usr/share/standin/" + n, "hash": h, "mode": 0o644})
    scopes = {s: {"files": files} for s in ("system", "user")}
    manifest = {"version": "2", "pool": pool, "mappings": {sub: {"scopes": scopes}}}
    out = io.BytesIO()
    with tarfile.open(fileobj=out, mode="w") as t:
        entries = [(base + ".pkg.lua", r["text"].encode()), ("manifest.json", json.dumps(manifest).encode())]
        entries += [("pool/" + h, b) for h, b in data.items()]
        for n, b in entries:
            i = tarfile.TarInfo(n)
            i.size = len(b)
            i.mode = 0o644
            t.addfile(i, io.BytesIO(b))
    return zstd.compress(out.getvalue())


class H(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):
        p = self.path.split("?")[0].strip("/").split("/")
        want_hash = p[-1].endswith(".hash")
        file = p[-1].removesuffix(".hash")
        body = None
        if file.endswith(".zpa") and len(p) > 4 and p[0] in TREES:
            body = archive(p[0], "@" + "/".join(p[1:-2]), p[-2], file)
        if body is None:
            self.send_response(404)
            body = b""
        else:
            if want_hash:
                body = f"{hashlib.sha512(body).hexdigest()}  {file}\n".encode()
            self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    do_HEAD = do_GET

    def log_message(self, fmt, *a):
        print(self.command, self.path, a[1] if len(a) > 1 else a, flush=True)


if __name__ == "__main__":
    ThreadingHTTPServer.request_queue_size = 256
    ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
