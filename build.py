"""
Build the release zip.

    python build.py            -> dist/ghost-input-tracker-<version>.zip
    python build.py --version  -> print the version

Everything is inside one folder, so unzipping doesn't scatter files. The tests and the
documents for maintainers are left out.
"""
import re
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
NAME = "ghost-input-tracker"
FILES = ["Ghost Input Tracker.bat", "ghost-input-tracker.ps1", "README.md", "LICENSE"]


def version():
    script = (ROOT / "ghost-input-tracker.ps1").read_text(encoding="utf-8")
    return re.search(r"^\$appVersion = '(\d+\.\d+\.\d+)'", script, re.MULTILINE).group(1)


def build():
    out = ROOT / "dist" / f"{NAME}-{version()}.zip"
    out.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as archive:
        for name in FILES:
            content = (ROOT / name).read_bytes().replace(b"\r\n", b"\n")
            if name.endswith(".bat"):               # Windows needs its own line endings here
                content = content.replace(b"\n", b"\r\n")
            entry = zipfile.ZipInfo(f"{NAME}/{name}", (2026, 1, 1, 0, 0, 0))
            entry.compress_type, entry.create_system = zipfile.ZIP_DEFLATED, 3
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, content)
    return out


if __name__ == "__main__":
    print(version() if "--version" in sys.argv else f"Wrote {build()}")
