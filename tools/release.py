"""Finds the parts of a release that fit together, and writes the text for its page.

    python tools/release.py choose ONLINE WEB
    python tools/release.py notes ONLINE WEB FILES > notes.md

ONLINE and WEB are clones of openmagic-stack-online and openmagic-stack-web. "choose" checks out in both of them the newest version
on their branch that has the rules engine of this 3D table, because one of the three often moves to a newer engine first.
FILES is the folder with what people download. The text is tools/friends/RELEASE.md. The workflow "Release" uses both, see README.md.
"""
import hashlib
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ENGINE = re.compile(r'openmagic-stack"?, rev = "([0-9a-f]{40})"')


def git(folder, *command):
    return subprocess.run(["git", *command], cwd=folder, check=True, stdout=subprocess.PIPE, encoding="utf-8").stdout.strip()


def engine_in(folder, commit="HEAD"):
    """The commit of the rules engine that this version has, or nothing if it has none or several."""
    # The web page has the engine as a submodule, the others name it in Cargo.toml.
    linked = git(folder, "ls-tree", "--format=%(objecttype) %(objectname)", commit, "engine").split()
    if linked[:1] == ["commit"]:
        return linked[1]
    manifest = "engine/Cargo.toml" if linked else "Cargo.toml"
    found = set(ENGINE.findall(git(folder, "show", f"{commit}:{manifest}")))
    return found.pop() if len(found) == 1 else None


def choose(*folders):
    engine = engine_in(ROOT)
    print(f"{engine[:7]}  the rules engine of this 3D table")
    for folder in folders:
        fitting = (c for c in git(folder, "rev-list", "--first-parent", "HEAD").split() if engine_in(folder, c) == engine)
        commit = next(fitting, None)
        if not commit:
            sys.exit(f"No version of {folder} has this engine, so there is nothing to publish yet.")
        git(folder, "checkout", "--quiet", "--detach", commit)
        print(f"{commit[:7]}  {folder}")


def notes(online, web, files):
    engine = engine_in(ROOT)
    if {engine_in(online), engine_in(web)} != {engine}:
        sys.exit("The parts have different rules engines. Use \"choose\" first.")
    words = (ROOT / "tools" / "friends" / "RELEASE.md").read_text(encoding="utf-8")
    sums = [f"{hashlib.sha256(f.read_bytes()).hexdigest()}  {f.name}" for f in sorted(pathlib.Path(files).iterdir())]
    commits = {name: git(folder, "rev-parse", "HEAD") for name, folder in (("TABLE", ROOT), ("SERVER", online), ("PAGE", web))}
    for name, value in (commits | {"ENGINE": engine, "SUMS": "\n".join(sums)}).items():
        words = words.replace(f"{{{name}}}", value)
    return words


def main():
    what, *folders = sys.argv[1:] or [""]
    if what == "choose" and len(folders) == 2:
        choose(*folders)
    elif what == "notes" and len(folders) == 3:
        print(notes(*folders))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
