"""Writes the licences of everything in a finished build into one file.

    python tools/licences.py path/to/LICENCES.txt

The Rust libraries come from cargo. What Godot is made of is a file of its own,
https://github.com/godotengine/godot/blob/4.8-stable/COPYRIGHT.txt
"""
import json
import pathlib
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
ENGINE = "git+https://github.com/Xioshiva/openmagic-stack?"
GODOT = """Godot Engine
============
Copyright (c) 2014-present Godot Engine contributors.
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
documentation files (the "Software"), to deal in the Software without restriction, including without limitation the
rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit
persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the
Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE
WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR
OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

What Godot itself is made of is in GODOT-COPYRIGHT.txt.
"""


def main():
    command = ["cargo", "metadata", "--format-version", "1", "--manifest-path", str(HERE.parent / "engine" / "Cargo.toml")]
    about = json.loads(subprocess.run(command, check=True, capture_output=True, encoding="utf-8").stdout)
    # Only what ends up in the program, not what is needed to build or test it.
    nodes = {node["id"]: node for node in about["resolve"]["nodes"]}
    used, todo = set(), [about["resolve"]["root"]]
    while todo:
        one = todo.pop()
        if one in used:
            continue
        used.add(one)
        todo += [d["pkg"] for d in nodes[one]["deps"] if any(k["kind"] is None for k in d["dep_kinds"])]
    out = [GODOT]
    for package in sorted(about["packages"], key=lambda p: p["name"]):
        # This project and the rules engine are under the GPL in LICENSE.
        if package["id"] not in used or not package["source"] or package["source"].startswith(ENGINE):
            continue
        title = f"{package['name']} {package['version']}"
        out.append(f"{title}\n{'=' * len(title)}\nLicence: {package['license']}\n{package['repository'] or ''}\n")
        folder = pathlib.Path(package["manifest_path"]).parent
        texts = sorted(f for f in folder.iterdir() if f.is_file() and f.name.upper().startswith(("LICENSE", "LICENCE", "COPYING", "COPYRIGHT", "NOTICE")))
        out += [f.read_text(encoding="utf-8", errors="replace").strip() + "\n" for f in texts]
    pathlib.Path(sys.argv[1]).write_text("\n".join(out), encoding="utf-8", newline="\n")
    print(f"{len(out) - 1} texts from {len(used)} packages")


if __name__ == "__main__":
    main()
