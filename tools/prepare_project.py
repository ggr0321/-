"""Expand the project art after checking out the repository. Requires Python 3.8+."""
import hashlib
import os
from pathlib import Path
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def unpack():
    total = 0
    for archive in sorted((ROOT / "game-art").glob("*.zip")):
        with zipfile.ZipFile(archive) as package:
            for info in package.infolist():
                target = ROOT / info.filename
                if info.is_dir() or target.resolve().parent == ROOT or not any(
                    parent in target.resolve().parents for parent in (ROOT / "assets", ROOT / "art_source")
                ):
                    raise ValueError("Unexpected asset path: " + info.filename)
                payload = package.read(info)
                if target.is_file() and hashlib.sha256(target.read_bytes()).digest() == hashlib.sha256(payload).digest():
                    continue
                target.parent.mkdir(parents=True, exist_ok=True)
                with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as output:
                    output.write(payload)
                os.replace(output.name, target)
                total += 1
    print(f"Project ready. Updated {total} asset files.")


if __name__ == "__main__":
    unpack()
