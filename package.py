"""Offline assembly from a clean CPython framework and explicit verified inputs."""
import hashlib
import io
import json
from pathlib import Path
import platform
import shutil
import stat
import subprocess
import sys
import zipfile

base = Path(sys.base_prefix)
root = Path(sys.argv[1]).resolve()
lib = root / "lib"
if (sys.platform, platform.machine(), sys.version_info[:2]) != ("darwin", "arm64", (3, 11)):
    raise SystemExit("Use native Mac arm64 CPython 3.11")
if not (base / "Python").is_file() or sys.prefix != sys.base_prefix:
    raise SystemExit("Use a clean Python.framework interpreter outside a virtual environment")
if root.parent.name != "Resources" or root.name != "Heart":
    raise SystemExit("Use bash build.sh build")
root.mkdir(parents=True, exist_ok=False)
lib.mkdir()
(root / "bin").mkdir()


def inputs(kind, directory):
    seen = set()
    for entry in json.loads(Path(kind + ".json").read_text()):
        name = entry["filename"]
        if not name or Path(name).name != name or name in seen:
            raise ValueError("Invalid input name")
        seen.add(name)
        path = Path(directory, name)
        if path.is_symlink() or not path.is_file() or path.stat().st_size != entry["bytes"]:
            raise ValueError("Missing or wrong size: " + name)
        data = path.read_bytes()
        if hashlib.sha256(data).hexdigest() != entry["sha256"]:
            raise ValueError("Wrong digest: " + name)
        yield name, data


for name, data in inputs("models", "assets"):
    if name not in {"kokoro-v1.0.onnx", "voices-v1.0.bin"}:
        raise ValueError(name)
    (root / name).write_bytes(data)
for name in ("worker.py", "english.py", "models.json", "THIRD_PARTY_NOTICES.md"):
    shutil.copyfile(name, root / name)
shutil.copytree("notices", root / "notices")

# Never install a wheel, process .pth files or import the wrapper.
for name, data in inputs("wheels", "wheelhouse"):
    package, version = name.split("-")[:2]
    if package not in {"kokoro_onnx", "numpy", "onnxruntime", "packaging"}:
        raise ValueError(name)
    metadata = f"{package}-{version}.dist-info"
    with zipfile.ZipFile(io.BytesIO(data)) as wheel:
        for item in wheel.infolist():
            path = Path(item.filename)
            if path.is_absolute() or ".." in path.parts or stat.S_ISLNK(item.external_attr >> 16):
                raise ValueError("Unsafe wheel member")
            if item.is_dir() or path.parts[0] not in {package, metadata}:
                continue
            dest = root / "packages" / path
            if package == "kokoro_onnx":
                if item.filename in ("kokoro_onnx/config.json", "kokoro_onnx/trim.py"):
                    dest = root / path.name
                elif item.filename != metadata + "/licenses/LICENSE":
                    continue
            dest.parent.mkdir(parents=True, exist_ok=True)
            with dest.open("xb") as out:
                out.write(wheel.read(item))

for name in ("config.json", "trim.py", "packages/onnxruntime/ThirdPartyNotices.txt",
             "packages/kokoro_onnx-0.4.9.dist-info/licenses/LICENSE"):
    if not (root / name).is_file():
        raise ValueError(name)

# Only use a pristine interpreter. Never copy a user's site-packages.
exclude = shutil.ignore_patterns("site-packages", "test", "tests", "idlelib", "tkinter",
    "ensurepip", "config-*", "__phello__", "__pycache__", "*.pyc", "_ssl.*",
    "_hashlib.*", "sitecustomize.py", "usercustomize.py", "*.pth", ".*")
shutil.copytree(base / "lib/python3.11", lib / "python3.11", ignore=exclude, symlinks=True)
if any(p.is_symlink() or any(k in p.name.lower() for k in ("espeak", "phonemizer"))
       for p in root.rglob("*")):
    raise ValueError("Unexpected link or speech dependency")

run = subprocess.check_call
exe = root / "bin/python3.11"
run(["xcrun", "clang", "-arch", "arm64", "-Wl,-headerpad_max_install_names",
     "-I", base / "include/python3.11", "launch.c", base / "Python", "-o", exe])
shutil.copyfile(base / "Python", lib / "Python")


def relocate(file):
    changes = []
    for line in subprocess.check_output(["otool", "-L", file], text=True).splitlines()[1:]:
        dep = line.strip().split(" (compatibility")[0]
        if dep.startswith(("/usr/lib/", "/System/Library/", "@")):
            continue
        name = Path(dep).name
        if name not in {"Python", "liblzma.5.dylib", "libsqlite3.dylib", "libmpdec.4.dylib"}:
            raise ValueError("Unexpected native dependency: " + name)
        target = lib / name
        if target == file:
            continue
        if not target.exists():
            shutil.copyfile(dep, target)
            relocate(target)
        changes.extend(["-change", dep, "@executable_path/../lib/" + name])
    if changes:
        run(["install_name_tool", *changes, file])
        run(["codesign", "-f", "-s", "-", file])


relocate(lib / "Python")
relocate(exe)
for module in (lib / "python3.11/lib-dynload").glob("*.so"):
    relocate(module)
