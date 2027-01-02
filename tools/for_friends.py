"""Packs the table for Windows and Linux into one zip that can be given to friends.

    python tools/for_friends.py GODOT OUT.zip [NOTE]

Runs on both systems, and needs there:
- GODOT, the program of the editor, with its export templates for Windows and Linux
- Rust, and `pip install ziglang cargo-zigbuild` for the library for Linux
- On Linux, MinGW for the library for Windows (Ubuntu or Debian: gcc-mingw-w64-x86-64)

Only files that git knows get into it, so looks with their models and pictures stay out. What is changed but not
committed yet goes into the zip as CHANGES.diff, because whoever gets the program has to be able to get its source. NOTE is a
sentence about this version for START-HERE.txt.

Both programs share TappedOutIsle.pck, which has everything but the programs and the rules engine.
"""
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile
import textwrap
import urllib.request
import zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
ON_WINDOWS = os.name == "nt"
# The Godot program for Linux needs this glibc itself. START-HERE.txt names systems that have it.
GLIBC = "2.34"
LINUX = "x86_64-unknown-linux-gnu"
WINDOWS = "x86_64-pc-windows-msvc" if ON_WINDOWS else "x86_64-pc-windows-gnu"
# Takes longer to build than usual, and makes the library smaller.
SMALL = {"CARGO_PROFILE_RELEASE_LTO": "fat", "CARGO_PROFILE_RELEASE_CODEGEN_UNITS": "1", "CARGO_PROFILE_RELEASE_STRIP": "symbols"}
# What may be started on Linux.
STARTS = ("start-on-linux.sh", "TappedOutIsle.x86_64")


def run(*command, **more):
    print(">", *command, flush=True)
    return subprocess.run([str(part) for part in command], check=True, encoding="utf-8", errors="replace", **more)


def git(*command):
    return run("git", *command, cwd=ROOT, stdout=subprocess.PIPE).stdout


def build_engine(into):
    """The rules engine for both systems, where rules.gdextension looks for it."""
    run("rustup", "target", "add", LINUX, WINDOWS)
    manifest = ("--release", "--locked", "--manifest-path", ROOT / "engine" / "Cargo.toml")
    out = ROOT / "engine" / "target" / "for-friends"
    env = os.environ | SMALL | {"CARGO_TARGET_DIR": str(out)}
    run("cargo", "zigbuild", "--target", f"{LINUX}.{GLIBC}", *manifest, env=env)
    # The library for Windows then needs nothing that has to be installed first.
    run("cargo", "build", "--target", WINDOWS, *manifest, env=env | {"RUSTFLAGS": "-C target-feature=+crt-static"})
    into.mkdir(parents=True)
    shutil.copy(out / LINUX / "release" / "librules_godot.so", into)
    shutil.copy(out / WINDOWS / "release" / "rules_godot.dll", into)


def export(godot, source, folder):
    """Both programs, with one TappedOutIsle.pck for both."""
    run(godot, "--headless", "--path", source, "--import")
    packs = []
    for preset, program in (("Windows", "TappedOutIsle.exe"), ("Linux", "TappedOutIsle.x86_64")):
        run(godot, "--headless", "--path", source, "--export-release", preset, folder / program)
        packs.append((folder / "TappedOutIsle.pck").read_bytes())
    if packs[0] != packs[1]:
        sys.exit("The two programs need different TappedOutIsle.pck files, so they cannot share one.")


def add_texts(godot, folder, note):
    licences = folder / "licences"
    licences.mkdir()
    for name in ("LICENSE", "NOTICE.md"):
        shutil.copy(ROOT / name, licences)
    run(sys.executable, ROOT / "tools" / "licences.py", licences / "LICENCES.txt")
    version = run(godot, "--version", stdout=subprocess.PIPE).stdout.strip().split(".stable")[0]
    address = f"https://raw.githubusercontent.com/godotengine/godot/{version}-stable/COPYRIGHT.txt"
    with urllib.request.urlopen(address) as answer:
        (licences / "GODOT-COPYRIGHT.txt").write_bytes(answer.read())
    # What the compilers add to the rules engine.
    rust = run("rustc", "--print", "sysroot", stdout=subprocess.PIPE).stdout.strip()
    shutil.copy(pathlib.Path(rust, "share/doc/rust/COPYRIGHT-library.html"), licences / "RUST-COPYRIGHT.html")
    if not ON_WINDOWS:
        shutil.copy("/usr/share/doc/mingw-w64-common/copyright", licences / "MINGW-COPYRIGHT.txt")
    friends = ROOT / "tools" / "friends"
    commit = git("rev-parse", "--short", "HEAD").strip()
    changes = git("diff", "HEAD")
    if changes:
        (folder / "licences" / "CHANGES.diff").write_text(changes, encoding="utf-8", newline="\n")
        commit += " with the changes in licences/CHANGES.diff"
    words = (friends / "START-HERE.txt").read_text(encoding="ascii").replace("COMMIT", commit)
    words = words.replace("NOTE\n", textwrap.fill(note, 79) + "\n\n" if note else "")
    (folder / "START-HERE.txt").write_text(words, encoding="ascii", newline="\r\n")
    start = (friends / "start-on-linux.sh").read_text(encoding="ascii")
    (folder / "start-on-linux.sh").write_text(start, encoding="ascii", newline="\n")


def check(folder):
    """Lets the program for this system play a game by itself."""
    program = folder / ("TappedOutIsle.exe" if ON_WINDOWS else "TappedOutIsle.x86_64")
    said = run(program, "--headless", "--", "--check", stdout=subprocess.PIPE, stderr=subprocess.STDOUT).stdout
    if "check: ok" not in said or "SCRIPT ERROR" in said:
        sys.exit(said)


def pack(folder, out):
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as zipped:
        for file in sorted(f for f in folder.rglob("*") if f.is_file()):
            name = file.relative_to(folder.parent).as_posix()
            about = zipfile.ZipInfo.from_file(file, name)
            about.compress_type = zipfile.ZIP_DEFLATED
            # As Linux writes it, so that the programs may be started there, also if this runs on Windows.
            about.create_system = 3
            about.external_attr = (0o100755 if file.name in STARTS else 0o100644) << 16
            zipped.writestr(about, file.read_bytes())
            print(f"  {file.stat().st_size / 1e6:6.1f} MB, packed {about.compress_size / 1e6:5.1f} MB  {name}")
    print(f"{out}: {pathlib.Path(out).stat().st_size / 1e6:.1f} MB")


def main():
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    godot, out = sys.argv[1:3]
    with tempfile.TemporaryDirectory() as place:
        source, folder = pathlib.Path(place, "source"), pathlib.Path(place, "TappedOutIsle")
        for name in git("ls-files", "-z").split("\0"):
            if name and (ROOT / name).is_file():
                (source / name).parent.mkdir(parents=True, exist_ok=True)
                shutil.copy(ROOT / name, source / name)
        folder.mkdir()
        build_engine(source / "engine" / "target" / "release")
        export(godot, source, folder)
        add_texts(godot, folder, " ".join(sys.argv[3:]))
        check(folder)
        pack(folder, out)


if __name__ == "__main__":
    main()
