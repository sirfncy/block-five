"""Bygger uppdateringspaket. Används av tools/release.sh.

  make_update.py shell                      skriver ut skalets kod (motor + project.godot + boot.gd)
  make_update.py pack <version> <builddir>  update-<plattform>.zip + update.json + releases/<version>.json

Paketet innehåller varje fil som skiljer sig från någon redan släppt nedladdning
med samma skal, så att alla kan gå direkt till den senaste versionen.
"""
import hashlib, json, pathlib, subprocess, sys, zipfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
PLATFORMS = ("windows", "macos")
SKIP = {"project.binary"}  # läses bara vid start och ingår i skalet


def shell():
    import os
    engine = subprocess.run([os.environ["GODOT"], "--version"], capture_output=True, text=True).stdout.strip().splitlines()[-1]
    h = hashlib.sha256(engine.encode())
    for f in ("project.godot", "scripts/autoload/boot.gd"):
        h.update((ROOT / f).read_bytes())
    return h.hexdigest()[:12]


def pack(version, build):
    build = pathlib.Path(build)
    info = json.loads((ROOT / "version.json").read_text())
    assert info["version"] == version
    old = [json.loads(p.read_text()) for p in (ROOT / "releases").glob("*.json") if p.stem != version]
    old = [o for o in old if o["shell"] == info["shell"]]
    record = {"version": version, "shell": info["shell"]}
    out = {**info, "files": {}}
    for plat in PLATFORMS:
        z = zipfile.ZipFile(build / f"pack-{plat}.zip")
        data = {i.filename: z.read(i) for i in z.infolist() if not i.is_dir()}
        sums = {k: hashlib.sha256(v).hexdigest()[:16] for k, v in data.items()}
        record[plat] = sums
        want = sorted(k for k in sums if k not in SKIP and any(o[plat].get(k) != sums[k] for o in old)) or ["version.json"]
        target = build / f"update-{plat}.zip"
        with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED) as u:
            for k in want:
                u.writestr(zipfile.ZipInfo(k, (2020, 1, 1, 0, 0, 0)), data[k], zipfile.ZIP_DEFLATED)
        raw = target.read_bytes()
        out["files"][plat] = {"size": len(raw), "sha256": hashlib.sha256(raw).hexdigest()}
        print(f"  {plat}: {len(want)} av {len(data)} filer, {len(raw) / 1e6:.2f} MB")
    (build / "update.json").write_text(json.dumps(out, ensure_ascii=False, indent=1))
    (ROOT / "releases" / f"{version}.json").write_text(json.dumps(record, separators=(",", ":"), sort_keys=True))
    newest = sorted(old, key=lambda o: [int(x) for x in o["version"].split(".")])
    print("  Alla med samma skal uppdateras automatiskt." if newest else "  Ny grundversion: äldre spel måste laddas ner på nytt.")


if sys.argv[1] == "shell":
    print(shell())
else:
    pack(*sys.argv[2:4])
