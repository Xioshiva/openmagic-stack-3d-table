"""Whether the parts of a release fit together, and the text for its page.

    python tools/release.py check ONLINE WEB
    python tools/release.py notes ONLINE WEB FILES > notes.md

ONLINE and WEB are folders with openmagic-stack-online and openmagic-stack-web, FILES is the one with what people download.
The text is tools/friends/RELEASE.md. The workflow "Release" uses both, see README.md.
"""
import hashlib
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ENGINE = re.compile(r'openmagic-stack"?, rev = "([0-9a-f]{40})"')


def commit(folder, what="HEAD"):
    return subprocess.run(["git", "rev-parse", what], cwd=folder, check=True, capture_output=True, encoding="utf-8").stdout.strip()


def engine_of(manifest):
    """The commit of the rules engine that this Cargo.toml names, every time the same one."""
    found = set(ENGINE.findall(pathlib.Path(manifest).read_text(encoding="utf-8")))
    if len(found) != 1:
        sys.exit(f"{manifest} names {len(found)} versions of the rules engine instead of one.")
    return found.pop()


def check(online, web):
    """Whoever plays together needs the same rules engine everywhere. Returns its commit."""
    engines = {
        "the 3D table": engine_of(ROOT / "engine" / "Cargo.toml"),
        "openmagic-stack-online": engine_of(pathlib.Path(online) / "Cargo.toml"),
        "openmagic-stack-web": commit(web, "HEAD:engine"),
    }
    if len(set(engines.values())) != 1:
        sys.exit("The parts have different rules engines, so they don't belong into one release:\n" + "\n".join(f"  {e[:7]}  {part}" for part, e in engines.items()))
    return engines["the 3D table"]


def notes(online, web, files):
    words = (ROOT / "tools" / "friends" / "RELEASE.md").read_text(encoding="utf-8")
    sums = [f"{hashlib.sha256(f.read_bytes()).hexdigest()}  {f.name}" for f in sorted(pathlib.Path(files).iterdir())]
    for name, value in {"TABLE": commit(ROOT), "SERVER": commit(online), "PAGE": commit(web), "ENGINE": check(online, web), "SUMS": "\n".join(sums)}.items():
        words = words.replace(f"{{{name}}}", value)
    return words


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    what, *folders = sys.argv[1:] or [""]
    if what == "check" and len(folders) == 2:
        print(f"All parts have the rules engine {check(*folders)}.")
    elif what == "notes" and len(folders) == 3:
        print(notes(*folders))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
