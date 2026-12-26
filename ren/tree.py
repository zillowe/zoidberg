"""What the recipes of a registry tree say, read as text."""
import os, re, functools

ENTRY = re.compile(r"@?([\w.+/-]+)(?::([\w.+-]+))?\s*(?:@?([<>=^~].*|\d.*))?$")


def field(text, name):
    m = re.search(rf"\n\t{name} = (\{{.*?\n\t\}}|[^\n]*?),?(?=\n)", text, re.S)
    if not m:
        return ""
    value = m.group(1)
    if value.startswith("{") and "}" in value.split("\n")[0]:
        value = value.split("\n")[0]
    return re.sub(r"(?m)--.*$", "", value)


def ids(text):
    out = []
    for s in re.findall(r'"([^"]+)"', text):
        m = ENTRY.match(s)
        if m:
            out.append("@" + m[1] + (":" + m[2] if m[2] else ""))
    return out


@functools.cache
def load(tree):
    """id -> {text, path, replaces: [old], sub_replaces: {sub: [old]}, subs}"""
    out = {}
    for d, dirs, files in os.walk(tree):
        dirs[:] = [x for x in dirs if not x.startswith(".")]
        rel = os.path.relpath(d, tree)
        name = os.path.basename(d) + ".pkg.lua"
        if name not in files or rel == ".":
            continue
        text = open(os.path.join(d, name)).read()
        sub = {}
        for m in re.finditer(r'(?:\["([^"]+)"\]|([\w-]+)) = \{([^{}]*)\}',
                             field(text, "sub_replaces")):
            sub[m[1] or m[2]] = ids(m[3])
        out["@" + rel] = dict(
            text=text, path=os.path.join(d, name), replaces=ids(field(text, "replaces")),
            sub_replaces=sub, subs=re.findall(r'"([^"]+)"', field(text, "sub_packages")))
    return out


def renames(tree):
    """old id -> [(new id, sub or None)]; a sub-package entry wins"""
    out = {}
    for new, r in load(tree).items():
        named = {o for v in r["sub_replaces"].values() for o in v}
        for old in r["replaces"]:
            if old not in named:
                out.setdefault(old, []).append((new, None))
        for sub, olds in r["sub_replaces"].items():
            for old in olds:
                out.setdefault(old, []).append((new, sub))
    return out
