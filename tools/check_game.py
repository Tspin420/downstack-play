"""Run desktop gameplay/regression suites with disposable save directories."""
import argparse
import os
from pathlib import Path
import subprocess
import sys
import tempfile

GAME = Path(__file__).resolve().parents[1] / "game"
SUITES = ("core", "gravity", "garbage", "buffer", "input", "input_audit", "settings",
          "controller_drop", "menu", "desktop", "visual", "update", "eos_menu",
          "eos_transport", "fix1")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default=os.getenv("GODOT_BIN", "godot"))
    args = parser.parse_args()
    if sys.platform not in ("win32", "linux"):
        raise SystemExit("This runner isolates the Windows APPDATA or Linux XDG save path.")
    subprocess.run([args.godot, "--headless", "--path", str(GAME), "--editor", "--import"], check=True)
    with tempfile.TemporaryDirectory() as folder:
        for suite in SUITES:
            profile = Path(folder) / suite
            (profile / "Godot/app_userdata/Downstack").mkdir(parents=True)
            env = {**os.environ, "APPDATA": str(profile), "XDG_DATA_HOME": str(profile)}
            command = [args.godot, "--headless", "--path", str(GAME),
                       "--script", f"res://tests/{suite}_test.gd"]
            result = subprocess.run(command, env=env, capture_output=True, text=True,
                                    encoding="utf8", errors="replace", timeout=60)
            output = result.stdout + result.stderr
            summary = [line for line in output.splitlines() if "TESTS:" in line or "REGRESSION END:" in line]
            if result.returncode or "SCRIPT ERROR" in output or not summary or "0 failures" not in summary[-1]:
                raise SystemExit(suite + " failed\n" + output)
            print(summary[-1], flush=True)


if __name__ == "__main__":
    main()
