import os, hashlib, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def read_version():
    for line in open(os.path.join(ROOT, "module.prop"), encoding="utf-8"):
        if line.startswith("version="):
            return line.split("=", 1)[1].strip()
    return "0.0"

VERSION = read_version()
BASE = "no-autorotate-v" + VERSION
OUT = os.path.join(ROOT, BASE + ".zip")
EXEC = {"service.sh", "action.sh", "uninstall.sh", "customize.sh",
        "bin/common.sh", "bin/nard", "bin/narctl", "bin/nar-event", "bin/nar-keys"}
SKIP_DIRS = {"test", "tools", ".git", ".github", ".idea"}
SKIP_FILES = {"README.md", "LICENSE", "CHANGELOG.md", ".gitignore", ".gitattributes"}

files = []
for dp, dns, fns in os.walk(ROOT):
    rel_dp = os.path.relpath(dp, ROOT).replace("\\", "/")
    if rel_dp == ".":
        rel_dp = ""
    if rel_dp.split("/")[0] in SKIP_DIRS or rel_dp.startswith("run"):
        dns[:] = []
        continue
    dns[:] = [d for d in dns if d not in SKIP_DIRS and d != "__pycache__"]
    for fn in fns:
        rel = (rel_dp + "/" + fn) if rel_dp else fn
        if rel.split("/")[0] in SKIP_FILES:
            continue
        if rel.endswith((".zip", ".log", ".pyc")):
            continue
        files.append(rel)
files.sort()

if os.path.exists(OUT):
    os.remove(OUT)
with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED) as z:
    for rel in files:
        zi = zipfile.ZipInfo(rel, date_time=(2024, 1, 1, 0, 0, 0))
        zi.compress_type = zipfile.ZIP_DEFLATED
        mode = 0o755 if rel in EXEC else 0o644
        zi.external_attr = (0o100000 | mode) << 16
        with open(os.path.join(ROOT, rel.replace("/", os.sep)), "rb") as f:
            z.writestr(zi, f.read())

print("打包:", OUT)
print("条目数:", len(files))
for rel in files:
    print(("  x " if rel in EXEC else "    ") + rel)
print("大小: %d bytes" % os.path.getsize(OUT))
print("SHA256:", hashlib.sha256(open(OUT, "rb").read()).hexdigest())
