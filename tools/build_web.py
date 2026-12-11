"""Rebuild the ready-to-publish docs folder with the matching Godot 4.7.2 editor."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
GAME = ROOT / "game"

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default=os.getenv("GODOT_BIN", "godot"))
    args = parser.parse_args()
    version = subprocess.check_output([args.godot, "--version"], text=True).strip()
    if "4.7.2" not in version:
        raise SystemExit("Install the Godot 4.7.2 standard editor and matching export templates.")
    with tempfile.TemporaryDirectory(dir=ROOT) as temp:
        build = Path(temp)
        for flags in (["--editor", "--import"], ["--export-release", "Web", str(build / "index.html")]):
            subprocess.run([args.godot, "--headless", "--path", str(GAME), *flags], check=True)
        for name in ("rooms.js", "rtc-config.js", "saves.js", "peerjs.min.js", "PeerJS-LICENSE.txt"):
            shutil.copyfile(GAME / "web" / name, build / name)
        shutil.copyfile(GAME / "LICENSE.txt", build / "Downstack-LICENSE.txt")
        for name in ("GODOT-LICENSE.txt","GODOT-THIRDPARTY.txt"):
            shutil.copyfile(GAME / "web" / name, build / name)
        (build / ".nojekyll").touch()
        for name in ("index.html","index.js","index.pck","index.wasm"):
            if not (build / name).is_file(): raise SystemExit("Missing export file "+name)
        site=ROOT/"docs"
        site.mkdir(exist_ok=True)
        for src in build.iterdir():
            if src.is_file(): shutil.copy2(src,site/src.name)

if __name__ == "__main__":
    main()
