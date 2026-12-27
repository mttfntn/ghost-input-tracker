"""The release zip, the documents and the privacy of the repository. Usage: python tests/test_package.py"""
import re
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))
import build  # noqa: E402


def ok(condition, what):
    if not condition:
        raise SystemExit(f"FAILED {what}")
    print("OK", what)


# The zip
with zipfile.ZipFile(build.build()) as archive:
    names = archive.namelist()
    ok(names == [f"{build.NAME}/{name}" for name in build.FILES], "the zip holds only what users need")
    bat = archive.read(f"{build.NAME}/Ghost Input Tracker.bat")
    ok(bat.count(b"\r\n") == bat.count(b"\n") > 0, "the .bat file has Windows line endings")
    ok(b"ghost-input-tracker.ps1" in bat, "the .bat file starts the script")
    ok(b"GNU GENERAL PUBLIC LICENSE" in archive.read(f"{build.NAME}/LICENSE"), "the license is included")

# Windows PowerShell reads a script without a signature as the system's old encoding
script = (ROOT / "ghost-input-tracker.ps1").read_bytes()
ok(script.isascii(), "the script is plain ASCII")

tracked = subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], cwd=ROOT, capture_output=True,
                         text=True, check=True).stdout.splitlines()
texts = {name: (ROOT / name).read_text(encoding="utf-8") for name in tracked
         if (ROOT / name).is_file() and not name.endswith(".png")}

# Links between the documents
for name, text in texts.items():
    if not name.endswith(".md"):
        continue
    for target in re.findall(r"\]\((?!https?://)([^)]+)\)", text):
        path, _, anchor = target.partition("#")
        document = ROOT / name if not path else (ROOT / name).parent / path
        ok(document.exists(), f"{name}: {target} exists")
        if anchor:
            titles = re.findall(r"^#+ (.+)$", document.read_text(encoding="utf-8"), re.MULTILINE)
            anchors = [re.sub(r"[^\w\- ]", "", title.lower()).replace(" ", "-") for title in titles]
            ok(anchor in anchors, f"{name}: section {anchor} exists")

# Nothing personal: user folders, the program's own data
personal = re.compile(r"[A-Z]:\\+Users\\+(?!Public)\w|/Users/\w|/home/\w")
for name, text in texts.items():
    ok(not personal.search(text), f"{name}: no personal folder")
data = [name for name in tracked if name.endswith(".log") or Path(name).name in {
    "known-devices.txt", "known-programs.txt", "trusted-programs.txt", "signatures.txt", "blocked-devices.txt", "watched-folder.txt"}]
ok(not data, "no log or settings in the repository")
print("All package tests passed")
