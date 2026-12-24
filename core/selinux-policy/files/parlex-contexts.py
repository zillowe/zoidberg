"""Writes the file labels Parlex Linux needs beside Fedora's, as CIL.

usage: parlex-contexts.py <file_contexts> <parlex.fc>

- What Fedora has in /usr/libexec is in /usr/lib on Parlex, so each of its
  labels is given to the path there as well, unless that one has its own.
- Entries for /usr/sbin and /var/run, which are links and never looked up,
  are given to /usr/bin and /run (as Fedora's *-convert.sh scripts do on an
  installed system).
- parlex.fc: the paths that differ in more than that.
"""

import re
import sys

KINDS = {
    None: "any",
    "--": "file",
    "-d": "dir",
    "-l": "symlink",
    "-s": "socket",
    "-p": "pipe",
    "-b": "block",
    "-c": "char",
}
MOVED = [
    ("/usr/libexec/", "/usr/lib/"),
    ("/usr/sbin/", "/usr/bin/"),
    ("/var/run/", "/run/"),
]


def entries(path):
    """(pattern, kind, context) of each line of a file_contexts file."""
    with open(path, encoding="utf-8") as file:
        for line in file:
            fields = line.split()
            if not fields or fields[0].startswith("#"):
                continue
            kind = fields[1] if len(fields) == 3 else None
            yield fields[0], KINDS[kind], fields[-1]


def cil(pattern, kind, context):
    """The CIL statement of an entry."""
    if context == "<<none>>":
        label = "()"
    else:
        user, role, kept, level = context.split(":", 3)
        low, _, high = level.partition("-")
        levels = " ".join(f"({part})" for part in (low, high or low))
        label = f"({user} {role} {kept} ({levels}))"
    return f'(filecon "{pattern}" {kind} {label})'


def main():
    """Prints the module."""
    policy = list(entries(sys.argv[1]))
    taken = {(pattern, kind) for pattern, kind, _ in policy}
    # Kinds overlap: a label for everything at a path is one for files too.
    paths = {pattern for pattern, _, _ in policy}
    extra = {}
    for pattern, kind, context in entries(sys.argv[2]):
        if (pattern, kind) not in taken:
            extra[pattern, kind] = context
    for pattern, kind, context in policy:
        for old, new in MOVED:
            if pattern.startswith(old):
                moved = new + pattern[len(old) :]
                if moved not in paths:
                    extra.setdefault((moved, kind), context)
    for (pattern, kind), context in sorted(extra.items()):
        # A label this version of the policy does not have is left out,
        # which optional does.
        name = re.sub(r"\W+", "_", f"{pattern}_{kind}")
        print(f"(optional parlex{name}\n\t{cil(pattern, kind, context)})")


if __name__ == "__main__":
    main()
