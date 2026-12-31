"""Exercise the unpacked portable build with a fresh profile in CI."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
from zipfile import ZipFile

from PIL import Image

mac = sys.platform == "darwin"
name = "FRONDA Cover Maker"
platform = "macOS-ARM64" if mac else "Windows-x64"
archive = Path(f"release/FRONDA-Cover-Maker-{platform}.zip").resolve()
with tempfile.TemporaryDirectory() as work:
    home = Path(work)
    if mac:
        subprocess.run(["ditto", "-x", "-k", archive, home], check=True)
        exe = home / f"{name}.app/Contents/MacOS" / name
        data = home / "Library/Application Support/FRONDA/CoverMaker"
        log = home / "Library/Logs" / name / "launch.log"
    else:
        with ZipFile(archive) as z:
            z.extractall(home)
        exe = home / name / f"{name}.exe"
        data = home / "AppData/Local/FRONDA/CoverMaker"
        log = data / "launch.log"
    data.mkdir(parents=True, exist_ok=True)
    image = home / "sample.png"
    Image.new("RGB", (320, 180), "navy").save(image)
    session = dict(title="Проверка", release_type="OVA", shared_image=str(image))
    (data / "session.json").write_text(json.dumps(session), encoding="utf-8")
    env = dict(os.environ, HOME=work, USERPROFILE=work, QT_QPA_PLATFORM="offscreen")
    proc = subprocess.Popen([exe], cwd=home, env=env)
    try:
        for _ in range(240):
            if proc.poll() is not None:
                raise RuntimeError(f"Exited before preview: {proc.returncode}")
            previews = list(data.rglob("preview-*.png"))
            if previews:
                time.sleep(1)
                with Image.open(previews[0]) as result:
                    result.load()
                    assert result.size == (1920, 1080)
                assert proc.poll() is None
                print("Verified packaged 1920x1080 preview:", platform)
                break
            time.sleep(.5)
        else:
            raise TimeoutError("Preview missing")
    finally:
        if proc.poll() is None:
            proc.terminate()
            proc.wait(timeout=15)
        if log.exists():
            print(log.read_text(encoding="utf-8", errors="replace")[-1400:])
